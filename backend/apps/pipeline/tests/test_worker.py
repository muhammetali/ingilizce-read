import os
import signal
from datetime import timedelta
from threading import Event

import pytest
from django.core.exceptions import ValidationError
from django.core.management import call_command
from django.db import OperationalError
from django.utils import timezone

from apps.audio.tests.factories import make_voice
from apps.content.models import Story
from apps.content.tests.factories import make_story
from apps.curriculum.models import Level
from apps.curriculum.services import seed_curriculum
from apps.curriculum.tests.factories import make_unit
from apps.pipeline import queue, worker
from apps.pipeline.answers import StoryDraft
from apps.pipeline.errors import ProductionError
from apps.pipeline.models import Job, StepRun, ValidationReport
from apps.pipeline.providers import llm_provider, manual
from apps.pipeline.providers.base import ProviderMisconfigured, ProviderRejected, ProviderUnavailable
from apps.pipeline.registry import STEPS
from apps.pipeline.samples import load_samples
from apps.pipeline.services import start_publishing
from apps.pipeline.steps.base import Step
from apps.pipeline.worker import Worker
from apps.publishing.tests.factories import make_course, make_course_unit, make_ready_story

pytestmark = pytest.mark.django_db
Status = Job.Status
KIND = Job.Kind.PRODUCE_STORY


class Line:
    """Three steps that write down when they run. The input of a step and what it does can be changed."""

    def __init__(self):
        self.ran = []
        self.inputs = {"write": 1, "explain": 1, "speak": 1}
        self.does = {}

    def steps(self):
        return tuple(Step(name, self._run(name), lambda job, name=name: self.inputs[name]) for name in self.inputs)

    def _run(self, name):
        def run(context):
            self.ran.append(name)
            self.does.get(name, lambda context: None)(context)

        return run


@pytest.fixture
def line(monkeypatch):
    line = Line()
    monkeypatch.setitem(STEPS, KIND, line.steps())
    return line


def work():
    """One attempt at the only job, without waiting for its time."""
    Job.objects.filter(status=Status.QUEUED).update(run_after=timezone.now())
    assert Worker().work_once()
    return Job.objects.get()


def raising(error):
    def run(context):
        raise error

    return run


def test_the_steps_run_in_order_and_leave_a_record(line):
    queue.enqueue(KIND)
    line.does["explain"] = lambda context: (context.log("ten sentences"), context.log("done"))
    job = work()
    assert (job.status, job.error) == (Status.SUCCEEDED, "")
    assert job.started_at <= job.finished_at
    assert line.ran == ["write", "explain", "speak"]
    runs = list(job.steps.all())
    assert [run.step for run in runs] == line.ran
    assert all(run.status == StepRun.Status.SUCCEEDED and run.finished_at and not run.was_cached for run in runs)
    assert runs[1].log == "ten sentences\ndone\n"


def test_without_a_job_there_is_nothing_to_do():
    assert not Worker().work_once()


def test_the_next_attempt_goes_on_where_the_last_one_failed(line):
    queue.enqueue(KIND)
    line.does["speak"] = raising(ProviderUnavailable("timeout"))
    job = work()
    assert (job.status, job.error) == (Status.QUEUED, "Dış hizmet yanıt vermedi.")
    assert job.steps.last().log == "ProviderUnavailable: timeout\n"
    line.does.clear()
    line.ran.clear()
    job = work()
    assert (job.status, job.error, line.ran) == (Status.SUCCEEDED, "", ["speak"])
    assert [run.was_cached for run in job.steps.all()][-3:] == [True, True, False]


def test_a_step_with_other_input_runs_again_and_so_does_everything_after_it(line):
    queue.enqueue(KIND)
    line.does["speak"] = raising(ProviderUnavailable("timeout"))
    work()
    line.ran.clear()
    line.does.clear()
    line.inputs["write"] = 2
    work()
    assert line.ran == ["write", "explain", "speak"]


def test_another_job_does_everything_itself(line):
    queue.enqueue(KIND)
    work()
    Job.objects.update(kind=Job.Kind.ANNOTATE_STORY)
    queue.enqueue(KIND)
    Worker().work_once()
    assert line.ran == ["write", "explain", "speak"] * 2


@pytest.mark.parametrize(
    ("error", "status", "text"),
    [
        (ProviderRejected("schema"), Status.FAILED, "Dış hizmet isteği geri çevirdi."),
        (ProviderMisconfigured("no key"), Status.FAILED, "Dış hizmetin ayarı eksik ya da yanlış."),
        (ValidationError("Hikâye onaylı."), Status.FAILED, "Hikâye onaylı."),
        (KeyError("lemma"), Status.QUEUED, ProductionError.panel_text),
    ],
)
def test_the_panel_says_what_happened_and_hopeless_work_is_not_repeated(line, error, status, text):
    queue.enqueue(KIND)
    line.does["write"] = raising(error)
    job = work()
    assert (job.status, job.error) == (status, text)
    assert type(error).__name__ in job.steps.get().log


def test_an_input_that_cannot_be_read_is_a_failure_of_the_step(monkeypatch):
    monkeypatch.setitem(STEPS, KIND, (Step("write", lambda context: None, lambda job: job.story.brief),))
    queue.enqueue(KIND)
    job = work()
    assert (job.status, job.steps.get().status) == (Status.QUEUED, StepRun.Status.FAILED)


def test_a_cancelled_job_stops_at_the_next_sign_of_life(line):
    queue.enqueue(KIND)

    def cancelled_meanwhile(context):
        queue.cancel(context.job)
        context.beat()
        line.ran.append("too far")

    line.does["write"] = cancelled_meanwhile
    job = work()
    assert (job.status, line.ran) == (Status.CANCELLED, ["write"])
    assert job.steps.get().status == StepRun.Status.FAILED


def test_a_job_that_was_cancelled_during_a_step_begins_no_other(line):
    queue.enqueue(KIND)
    line.does["write"] = lambda context: queue.cancel(context.job)
    job = work()
    assert (job.status, line.ran) == (Status.CANCELLED, ["write"])


def test_the_story_of_a_cancelled_job_is_free_once_the_worker_has_let_go(line):
    story = make_story()
    queue.enqueue(KIND, story)
    seen = []

    def cancelled_meanwhile(context):
        queue.cancel(context.job)
        # Somebody presses a button of the story now, while this step may still write.
        with pytest.raises(ValidationError, match="bitmemiş bir iş var"):
            queue.check_free(story)
        seen.append("held")

    line.does["write"] = cancelled_meanwhile
    job = work()
    assert (job.status, job.locked_by, seen, line.ran) == (Status.CANCELLED, "", ["held"], ["write"])
    queue.check_free(story)


def test_a_failing_step_of_a_cancelled_job_lets_go_as_well(line):
    story = make_story()
    queue.enqueue(KIND, story)

    def cancelled_and_broken(context):
        queue.cancel(context.job)
        raise ProductionError("broken")

    line.does["write"] = cancelled_and_broken
    job = work()
    assert (job.status, job.locked_by) == (Status.CANCELLED, "")
    queue.check_free(story)


def test_produced_from_the_queue_a_story_waits_for_its_review():
    seed_curriculum()
    sample = load_samples()[0]
    level = Level.objects.get(code=sample.unit["level"])
    make_voice(language=level.language, provider_voice="hum-1", is_default=True)
    story = Story.objects.create(unit=make_unit(level=level), order=1, title="-", brief=sample.brief)
    queue.enqueue(KIND, story)
    job = work()
    assert (job.status, job.error) == (Status.SUCCEEDED, "")
    assert [run.step for run in job.steps.all()] == ["write", "annotate", "check", "speak", "assemble", "review"]
    story.refresh_from_db()
    assert (story.status, story.title) == (Story.Status.IN_REVIEW, sample.story["title"])
    assert story.narrations.count() == story.texts.count() == 1


@pytest.fixture
def own_signals():
    before = {number: signal.getsignal(number) for number in (signal.SIGTERM, signal.SIGINT)}
    yield
    for number, handler in before.items():
        signal.signal(number, handler)


# With real transactions: the worker renews its connection, which would end the one around an ordinary test.
@pytest.mark.django_db(transaction=True)
def test_a_worker_that_is_told_to_stop_finishes_the_step_and_gives_the_job_back(line, own_signals):
    queue.enqueue(KIND)
    line.does["write"] = lambda context: os.kill(os.getpid(), signal.SIGTERM)
    call_command("run_worker")
    job = Job.objects.get()
    assert (job.status, job.attempts, line.ran) == (Status.QUEUED, 0, ["write"])
    assert job.steps.get().status == StepRun.Status.SUCCEEDED
    work()
    assert line.ran == ["write", "explain", "speak"]


def test_a_worker_that_is_told_to_stop_ends_a_long_step_at_its_next_sign_of_life(line):
    # A new version is put on the server while a step waits for hours, for an answer that is written by hand.
    queue.enqueue(KIND)
    this = Worker()

    def long_work(context):
        context.beat()
        line.ran.append("going on")
        this.stop()
        context.beat()
        line.ran.append("too far")

    line.does["write"] = long_work
    Job.objects.update(run_after=timezone.now())
    assert this.work_once()
    job = Job.objects.get()
    # Neither an attempt nor a wait: the next worker takes the job at once.
    assert (job.status, job.attempts, job.locked_by, line.ran) == (Status.QUEUED, 0, "", ["write", "going on"])
    assert job.run_after <= timezone.now()
    run = job.steps.get()
    assert (run.status, run.log) == (StepRun.Status.FAILED, "Durduruldu.\n")
    del line.does["write"]
    assert Worker().work_once()
    assert line.ran == ["write", "going on", "write", "explain", "speak"]
    assert Job.objects.get().status == Status.SUCCEEDED


def test_a_worker_that_stops_does_not_wait_for_an_answer_that_is_written_by_hand(line, settings, tmp_path, monkeypatch):
    settings.LLM_PROVIDER = settings.LLM_MODEL = "manual"
    settings.WORK_STORAGE_DIR = tmp_path
    monkeypatch.setattr(manual, "LOOK_SECONDS", 0)
    queue.enqueue(KIND)
    this, looks = Worker(), []

    def ask(context):
        def beat():
            looks.append(1)
            if len(looks) == 3:
                this.stop()
            if len(looks) > 50:
                pytest.fail("still waiting")
            context.beat()

        llm_provider().generate(system="You write.", user="A story.", schema=StoryDraft, purpose="story", beat=beat)

    line.does["write"] = ask
    Job.objects.update(run_after=timezone.now())
    assert this.work_once()
    job = Job.objects.get()
    assert (job.status, job.attempts, len(looks)) == (Status.QUEUED, 0, 3)


def test_a_worker_knows_when_it_has_been_silent_for_too_long(line):
    # The queue takes it for gone then and gives its job to another worker.
    queue.enqueue(KIND)
    this, seen = Worker(), []
    limit = queue.SILENCE_LIMIT

    def silent(context):
        now = timezone.now()
        seen.append(this.is_silent(now + limit - timedelta(seconds=5)))
        seen.append(this.is_silent(now + limit + timedelta(seconds=5)))
        Job.objects.update(locked_at=now - limit * 2)
        context.beat()
        seen.append(this.is_silent(now + limit - timedelta(seconds=5)))

    line.does["write"] = silent
    assert not this.is_silent(timezone.now() + limit * 2), "no job at hand"
    Job.objects.update(run_after=timezone.now())
    assert this.work_once()
    assert seen == [False, True, False]
    assert not this.is_silent(timezone.now() + limit * 2), "no job at hand"


@pytest.mark.django_db(transaction=True)
def test_a_worker_that_is_stuck_ends_its_process(line, monkeypatch):
    # Nobody else looks at it: the container starts again, and the next worker finds the job that was left.
    monkeypatch.setattr(queue, "SILENCE_LIMIT", timedelta(milliseconds=30))
    monkeypatch.setattr(worker, "WATCH_SECONDS", 0.01)
    ended, noticed = [], Event()

    def give_up(code):
        ended.append(code)
        noticed.set()

    this = Worker(give_up=give_up)
    queue.enqueue(KIND)

    def stuck(context):
        assert noticed.wait(20), "nobody noticed"
        this.stop()

    line.does["write"] = stuck
    this.run()
    assert ended
    assert set(ended) == {worker.STUCK}
    assert not this.is_watching()


def test_a_database_that_is_away_does_not_end_the_worker(monkeypatch):
    monkeypatch.setattr(worker, "IDLE_SECONDS", 0)
    this, calls = Worker(), []

    def work_once():
        calls.append(1)
        if len(calls) < 3:
            raise OperationalError("connection refused")
        this.stop()
        return False

    monkeypatch.setattr(this, "work_once", work_once)
    this.run()
    assert len(calls) == 3


def test_the_panel_shows_a_report_in_words(admin_client):
    issues = [
        {"code": "digits", "severity": "warning", "sentence_index": 2, "message": "“3” yazıyla yazılmalı."},
        {"code": "length", "severity": "error", "sentence_index": None, "message": "Too <long>"},
    ]
    report = ValidationReport.objects.create(
        story=make_story("The bus stops."),
        passed=False,
        issues=issues,
        metrics={"words": 3, "above_level": {"bus|NOUN": "A2"}},
    )
    page = admin_client.get(f"/admin/pipeline/validationreport/{report.pk}/change/").content.decode()
    error, warning = "<b>Hata</b>, Hikâye: Too &lt;long&gt;", "<b>Uyarı</b>, 3. cümle: “3” yazıyla yazılmalı."
    assert 0 < page.index(error) < page.index(warning)
    assert "Kelime: 3" in page
    assert "Seviye üstü sözcükler: bus|NOUN (A2)" in page


def test_the_worker_can_do_every_kind_of_job():
    assert STEPS.keys() == set(Job.Kind)


def test_publishing_says_what_was_published_and_what_was_left_out():
    course = make_course()
    unit = make_course_unit(course)
    make_ready_story(course, unit)
    make_ready_story(course, unit, order=2).narrations.all().delete()
    start_publishing(course, "İlk yayın")
    job = work()
    assert (job.status, job.error) == (Status.SUCCEEDED, "")
    release = course.releases.get()
    assert (release.version, release.notes) == (1, "İlk yayın")
    log = job.steps.get().log
    assert f"Yayınlandı: {release}, 1 hikâye" in log
    assert "Atlandı: The Wrong Bus." in log


def test_a_course_with_nothing_to_publish_is_not_tried_again():
    course = make_course()
    make_course_unit(course)
    start_publishing(course)
    job = work()
    assert (job.status, job.attempts) == (Status.FAILED, 1)
    assert "Yayınlanacak hikâye yok" in job.error
