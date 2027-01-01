from concurrent.futures import ThreadPoolExecutor
from datetime import timedelta
from threading import Barrier

import pytest
from django.core.exceptions import ValidationError
from django.db import IntegrityError, connection, transaction
from django.urls import reverse
from django.utils import timezone

from apps.content.tests.factories import make_story
from apps.pipeline import queue
from apps.pipeline.models import Job, StepRun
from apps.publishing.tests.factories import make_course

pytestmark = pytest.mark.django_db
Status = Job.Status
KIND = Job.Kind.PRODUCE_STORY


def running(**values):
    queue.enqueue(KIND, **values)
    return queue.claim("worker-1")


def stored(job):
    return Job.objects.get(pk=job.pk)


# Taking a job


def test_the_job_that_waits_longest_comes_first():
    first, second = queue.enqueue(KIND), queue.enqueue(KIND)
    assert [queue.claim("worker-1"), queue.claim("worker-1"), queue.claim("worker-1")] == [first, second, None]
    first = stored(first)
    assert (first.status, first.attempts, first.locked_by) == (Status.RUNNING, 1, "worker-1")
    assert first.locked_at == first.started_at


def test_a_job_waits_until_its_time():
    job = queue.enqueue(KIND)
    Job.objects.update(run_after=timezone.now() + timedelta(minutes=1))
    assert queue.claim("worker-1") is None
    Job.objects.update(run_after=timezone.now())
    assert queue.claim("worker-1") == job


def test_only_the_asked_job_is_taken():
    queue.enqueue(KIND)
    second = queue.enqueue(KIND)
    assert queue.claim("worker-1", only=second) == second


@pytest.mark.django_db(transaction=True)
def test_two_workers_never_take_the_same_job():
    jobs = {queue.enqueue(KIND).pk for _ in range(20)}
    start = Barrier(4)

    def work(number):
        taken = []
        try:
            start.wait()
            while job := queue.claim(f"worker-{number}"):
                taken.append(job.pk)
        finally:
            connection.close()
        return taken

    with ThreadPoolExecutor(4) as pool:
        taken = [pk for part in pool.map(work, range(4)) for pk in part]
    assert len(taken) == 20
    assert set(taken) == jobs


# One story, one job


def test_a_story_has_one_unfinished_job_at_a_time():
    story = make_story()
    job = running(story=story)
    with pytest.raises(ValidationError, match="bitmemiş bir iş var"):
        queue.enqueue(KIND, story)
    queue.succeed(job)
    queue.enqueue(KIND, story)


def test_the_database_refuses_a_second_unfinished_job_too():
    story = make_story()
    Job.objects.create(kind=KIND, story=story)
    with pytest.raises(IntegrityError), transaction.atomic():
        Job.objects.create(kind=KIND, story=story, status=Status.RUNNING)


# How a job ends


def test_a_failed_job_waits_longer_before_every_attempt_and_then_stays_failed():
    job, waits = running(), []
    for _ in range(2):
        before = timezone.now()
        queue.fail(job, "Dış hizmet yanıt vermedi.", try_again=True)
        job = stored(job)
        assert (job.status, job.locked_by, job.locked_at) == (Status.QUEUED, "", None)
        waits.append(round((job.run_after - before).total_seconds()))
        Job.objects.update(run_after=timezone.now())
        job = queue.claim("worker-1")
    assert waits == [30, 120]
    queue.fail(job, "Dış hizmet yanıt vermedi.", try_again=True)
    job = stored(job)
    assert (job.status, job.attempts, job.error) == (Status.FAILED, 3, "Dış hizmet yanıt vermedi.")
    assert job.finished_at


def test_a_job_without_hope_fails_at_once():
    job = running()
    queue.fail(job, "Dış hizmetin ayarı eksik ya da yanlış.", try_again=False)
    assert (stored(job).status, stored(job).attempts) == (Status.FAILED, 1)


def test_a_job_that_is_handed_back_has_lost_no_attempt():
    job = running()
    queue.hand_back(job)
    assert (stored(job).status, stored(job).attempts) == (Status.QUEUED, 0)
    assert queue.claim("worker-2") == job


# Signs of life


def test_the_job_of_a_silent_worker_goes_to_another_one():
    job = running()
    run = StepRun.objects.create(job=job, step="write")
    Job.objects.update(locked_at=timezone.now() - queue.SILENCE_LIMIT + timedelta(minutes=1))
    assert queue.requeue_abandoned() == 0
    Job.objects.update(locked_at=timezone.now() - queue.SILENCE_LIMIT - timedelta(minutes=1))
    assert queue.requeue_abandoned() == 1
    assert stored(job).status == Status.QUEUED
    run.refresh_from_db()
    assert run.status == StepRun.Status.FAILED

    Job.objects.update(run_after=timezone.now())
    other = queue.claim("worker-2")
    assert (other, other.attempts) == (job, 2)
    # The first one comes back to life: it must not touch the job any more.
    for act in (queue.beat, queue.succeed, queue.hand_back, lambda job: queue.fail(job, "", try_again=True)):
        with pytest.raises(queue.JobLost):
            act(job)
    assert (stored(job).status, stored(job).locked_by) == (Status.RUNNING, "worker-2")


def test_a_job_that_keeps_ending_its_worker_is_given_up():
    running()
    for _ in range(3):
        Job.objects.update(locked_at=timezone.now() - queue.SILENCE_LIMIT * 2)
        queue.requeue_abandoned()
        Job.objects.update(run_after=timezone.now())
        queue.claim("worker-1")
    job = Job.objects.get()
    assert (job.status, job.attempts, job.error) == (Status.FAILED, 3, "İşçi işi yarıda bıraktı.")


def test_a_sign_of_life_keeps_the_job():
    job = running()
    Job.objects.update(locked_at=timezone.now() - queue.SILENCE_LIMIT * 2)
    queue.beat(job)
    assert queue.requeue_abandoned() == 0


# From the panel


def test_a_waiting_job_can_be_cancelled_and_never_starts():
    job = queue.enqueue(KIND)
    queue.cancel(job)
    assert stored(job).status == Status.CANCELLED
    assert queue.claim("worker-1") is None
    with pytest.raises(ValidationError, match="yalnızca sıradaki ya da çalışan"):
        queue.cancel(job)


def test_a_running_job_that_is_cancelled_holds_its_story_until_its_worker_lets_go():
    story = make_story()
    job = queue.claim("worker-1", only=queue.enqueue(KIND, story))
    queue.cancel(job)
    assert stored(job).status == Status.CANCELLED
    # The step at hand may still be writing: nobody else gets the story yet.
    for refused in (lambda: queue.check_free(story), lambda: queue.enqueue(KIND, story), lambda: queue.retry(job)):
        with pytest.raises(ValidationError, match="bitmemiş bir iş var"):
            refused()
    with pytest.raises(queue.JobLost):
        queue.beat(job)
    queue.let_go(job)
    assert (stored(job).status, stored(job).locked_by) == (Status.CANCELLED, "")
    queue.check_free(story)
    queue.enqueue(KIND, story)


def test_a_worker_lets_go_of_its_own_job_only():
    story = make_story()
    job = queue.claim("worker-1", only=queue.enqueue(KIND, story))
    Job.objects.update(locked_at=timezone.now() - queue.SILENCE_LIMIT * 2)
    queue.requeue_abandoned()
    Job.objects.update(run_after=timezone.now())
    assert queue.claim("worker-2") == job
    queue.let_go(job)
    assert (stored(job).status, stored(job).locked_by) == (Status.RUNNING, "worker-2")
    with pytest.raises(ValidationError, match="bitmemiş bir iş var"):
        queue.check_free(story)


def test_a_cancelled_job_of_a_worker_that_is_gone_holds_its_story_no_longer():
    story = make_story()
    job = queue.claim("worker-1", only=queue.enqueue(KIND, story))
    queue.cancel(job)
    Job.objects.update(locked_at=timezone.now() - queue.SILENCE_LIMIT + timedelta(minutes=1))
    assert queue.requeue_abandoned() == 0
    with pytest.raises(ValidationError, match="bitmemiş bir iş var"):
        queue.check_free(story)
    Job.objects.update(locked_at=timezone.now() - queue.SILENCE_LIMIT - timedelta(minutes=1))
    assert queue.requeue_abandoned() == 0
    queue.check_free(story)
    assert (stored(job).status, stored(job).locked_by, stored(job).locked_at) == (Status.CANCELLED, "", None)


def test_a_cancelled_or_failed_job_starts_again_from_zero():
    job = running()
    with pytest.raises(ValidationError, match="yeniden denenir"):
        queue.retry(job)
    queue.fail(job, "Hata", try_again=False)
    queue.retry(job)
    job = stored(job)
    assert (job.status, job.attempts, job.finished_at) == (Status.QUEUED, 0, None)
    assert queue.claim("worker-1") == job


def test_a_job_is_not_started_again_beside_another_one_of_its_story():
    story = make_story()
    old = queue.enqueue(KIND, story)
    queue.cancel(old)
    queue.enqueue(KIND, story)
    with pytest.raises(ValidationError, match="bitmemiş bir iş var"):
        queue.retry(old)


def act(client, action, *jobs):
    data = {"action": action, "_selected_action": [job.pk for job in jobs]}
    return client.post(reverse("admin:pipeline_job_changelist"), data, follow=True).content.decode()


def test_the_panel_cancels_and_retries_and_says_what_was_not_possible(admin_client):
    finished, waiting = running(), queue.enqueue(KIND)
    queue.succeed(finished)
    page = act(admin_client, "cancel", waiting, finished)
    assert f"#{waiting.pk}” iptal edildi." in page
    assert f"#{finished.pk}: yalnızca sıradaki ya da çalışan iş iptal edilir." in page
    assert (stored(waiting).status, stored(finished).status) == (Status.CANCELLED, Status.SUCCEEDED)
    assert f"#{waiting.pk}” yeniden sıraya alındı." in act(admin_client, "retry", waiting)
    assert stored(waiting).status == Status.QUEUED


def test_somebody_who_may_only_look_gets_no_buttons(client, django_user_model):
    from django.contrib.auth.models import Permission

    user = django_user_model.objects.create_user("reader", password="secret", is_staff=True)
    user.user_permissions.add(Permission.objects.get(codename="view_job"))
    client.force_login(user)
    job = queue.enqueue(KIND)
    act(client, "cancel", job)
    assert stored(job).status == Status.QUEUED


def test_a_course_is_published_by_one_job_at_a_time():
    course, other = make_course(), make_course()
    old = queue.enqueue(Job.Kind.PUBLISH_COURSE, course=course)
    with pytest.raises(ValidationError, match="bitmemiş bir iş var"):
        queue.enqueue(Job.Kind.PUBLISH_COURSE, course=course)
    queue.enqueue(Job.Kind.PUBLISH_COURSE, course=other)
    queue.cancel(old)
    queue.enqueue(Job.Kind.PUBLISH_COURSE, course=course)
    with pytest.raises(ValidationError, match="bitmemiş bir iş var"):
        queue.retry(old)
