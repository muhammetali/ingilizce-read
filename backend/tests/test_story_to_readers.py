"""The whole way of a story: from a note in the panel to the phone, a correction, and the way back.

Only the model, the parser and the voice are not the real ones.
"""

import json
from pathlib import Path

import pytest
from django.urls import reverse
from django.utils import timezone

from apps.api.models import StaffToken
from apps.api.services import issue_token
from apps.audio.tests.factories import make_voice
from apps.content.models import Story, TokenGloss
from apps.curriculum.models import Course, UnitText
from apps.curriculum.services import seed_curriculum
from apps.curriculum.tests.factories import make_unit
from apps.pipeline.models import Job
from apps.pipeline.samples import load_samples
from apps.pipeline.worker import Worker
from apps.publishing.files import pointer_path, sha256
from apps.publishing.models import Release
from apps.publishing.schemas import CatalogManifest, CatalogPointer, SupportLayer
from apps.review.forms import CHECKLIST

pytestmark = pytest.mark.django_db


class Phone:
    """Finds everything from one address, and believes only what has the promised hash."""

    def __init__(self, folder: Path, course: str):
        self.folder, self.course = folder, course

    def read(self, ref) -> bytes:
        data = (self.folder / ref.path).read_bytes()
        assert (sha256(data), len(data)) == (ref.sha256, ref.bytes)
        return data

    def catalog(self) -> CatalogManifest:
        pointer = CatalogPointer.model_validate_json((self.folder / pointer_path(self.course)).read_bytes())
        return CatalogManifest.model_validate_json(self.read(pointer.manifest))

    def meanings(self) -> SupportLayer:
        """Of the only story, after all of its files were fetched."""
        [story] = self.catalog().stories
        self.read(story.files.base)
        for narration in story.files.narrations.values():
            for ref in (narration.audio, narration.timings, narration.words_audio, narration.words):
                self.read(ref)
        return SupportLayer.model_validate_json(self.read(story.files.support))


def work() -> Job:
    Job.objects.filter(status=Job.Status.QUEUED).update(run_after=timezone.now())
    assert Worker().work_once()
    job = Job.objects.first()
    assert (job.status, job.error) == (Job.Status.SUCCEEDED, "")
    return job


def approve(client, story):
    """Look at every error, tick the list, press the button."""
    report = story.validation_reports.first()
    for number, issue in enumerate(report.issues):
        if issue["severity"] == "error" and not issue["accepted"]:
            client.post(reverse("admin:review_accept", args=[story.pk, report.pk, number]), {"reason": "tolerated"})
    done = [str(number) for number in range(len(CHECKLIST))]
    client.post(reverse("admin:review_decide", args=[story.pk]), {"status": "approved", "done": done})
    story.refresh_from_db()
    assert story.status == Story.Status.APPROVED


def publish(client, course) -> Release:
    client.post(reverse("admin:review_publish", args=[course.pk]), {"notes": ""})
    work()
    return Release.objects.get(is_current=True)


def test_from_a_note_to_the_reader_and_back(admin_client, admin_user, client, settings):
    seed_curriculum()
    sample = load_samples()[0]
    course = Course.objects.get(code=sample.course)
    Course.objects.update(is_published=True)
    unit = make_unit(level=course.learning_language.levels.get(code=sample.unit["level"]), is_published=True)
    UnitText.objects.create(unit=unit, language=course.support_language, **sample.unit["text"])
    make_voice(language=course.learning_language, provider_voice="hum-1", is_default=True)

    story = Story.objects.create(unit=unit, order=1, brief=sample.brief)
    stories = reverse("admin:content_story_changelist")
    admin_client.post(stories, {"action": "produce", "_selected_action": [story.pk]})
    work()
    story.refresh_from_db()
    assert story.status == Story.Status.IN_REVIEW

    # The staff's own phone has it before it is approved, and the review page shows the same word questions.
    header = {"Authorization": f"Bearer {issue_token(StaffToken(user=admin_user, name='Phone'))}"}
    preview = client.get("/v1/preview/catalog", {"course": course.code}, headers=header).json()
    [entry] = preview["stories"]
    asked = client.get(entry["files"]["support"]["path"], headers=header).json()["support"]["vocab_items"]
    page = admin_client.get(reverse("admin:review_story", args=[story.pk]))
    assert [question.options for question in page.context["word_questions"]] == [item["options"] for item in asked]
    assert len(asked) == 4

    approve(admin_client, story)
    first = publish(admin_client, course)
    phone = Phone(settings.PUBLISH_DIR, course.code)
    assert [item.model_dump(mode="json") for item in phone.meanings().vocab_items] == asked
    files = {path for path in settings.PUBLISH_DIR.rglob("*") if path.is_file()}

    # A meaning is corrected. Readers keep the old one until the course is published again.
    admin_client.post(reverse("admin:review_decide", args=[story.pk]), {"status": "in_review"})
    gloss = TokenGloss.objects.filter(token__sentence__story=story).first()
    url = reverse("admin:review_edit", args=[story.pk, "word", gloss.token_id])
    forms = admin_client.get(url).context["parts"]
    data = {f"{form.prefix}-{name}": form[name].value() or "" for form in forms for name in form.fields}
    assert admin_client.post(url, data | {"part-0-gloss": "düzeltilmiş anlam"}).status_code == 204
    assert phone.meanings().sentences[0].tokens[0].gloss == gloss.gloss
    admin_client.post(reverse("admin:review_job", args=[story.pk, "check"]))
    work()
    approve(admin_client, story)
    second = publish(admin_client, course)
    assert phone.meanings().sentences[0].tokens[0].gloss == "düzeltilmiş anlam"
    assert phone.catalog().version == second.version == 2
    # Nothing was overwritten: whoever still reads the old catalog finds its files.
    assert files < {path for path in settings.PUBLISH_DIR.rglob("*") if path.is_file()}
    old, new = (release.manifest["stories"][0]["files"] for release in (first, second))
    assert old["base"] == new["base"]
    assert old["support"]["path"] != new["support"]["path"]

    releases = reverse("admin:publishing_release_changelist")
    admin_client.post(releases, {"action": "make_current", "_selected_action": [first.pk]})
    assert phone.catalog().version == 1
    assert phone.meanings().sentences[0].tokens[0].gloss == gloss.gloss
    assert json.loads((settings.PUBLISH_DIR / "v1/courses.json").read_bytes())["courses"][0]["code"] == course.code
