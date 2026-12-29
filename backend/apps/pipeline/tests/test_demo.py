import json

import pytest
from django.core.management import CommandError, call_command

from apps.audio.models import Voice
from apps.audio.tests.factories import make_voice
from apps.content.models import Story
from apps.curriculum.models import Course
from apps.curriculum.services import seed_curriculum
from apps.pipeline.models import Job
from apps.pipeline.providers.base import ProviderUnavailable
from apps.pipeline.providers.fake import FakeTts
from apps.pipeline.samples import load_samples
from apps.publishing import schemas
from apps.publishing.files import pointer_path, sha256
from apps.publishing.packages import check_layers
from apps.publishing.storage import publish_storage

pytestmark = pytest.mark.django_db


@pytest.fixture(autouse=True)
def curriculum(settings, tmp_path):
    settings.PUBLISH_DIR = tmp_path / "publish"
    settings.WORK_STORAGE_DIR = tmp_path / "work"
    seed_curriculum()


def published(schema, path):
    return schema.model_validate_json(publish_storage().read(path))


def current():
    """The catalog a phone would get now."""
    pointer = published(schemas.CatalogPointer, pointer_path("en-tr"))
    data = publish_storage().read(pointer.manifest.path)
    assert sha256(data) == pointer.manifest.sha256
    return schemas.CatalogManifest.model_validate_json(data)


def test_a_phone_finds_both_stories_with_everything_that_belongs_to_them():
    call_command("make_demo_content")
    catalog = current()
    assert catalog.version == 1
    stories = catalog.stories
    assert {story.title for story in stories} == {sample.story["title"] for sample in load_samples()}
    assert [voice.is_default for voice in catalog.voices].count(True) == 1

    for story in stories:
        files = story.files
        base = published(schemas.BaseLayer, files.base.path)
        support = published(schemas.SupportLayer, files.support.path)
        assert files.narrations.keys() == {voice.code for voice in catalog.voices}
        for narration in files.narrations.values():
            timings = published(schemas.Timings, narration.timings.path)
            words = published(schemas.WordClips, narration.words.path)
            check_layers(base, support, timings, words)
            for ref in (narration.audio, narration.words_audio):
                assert publish_storage().read(ref.path)[4:8] == b"ftyp"


def test_a_story_that_a_failed_run_left_behind_is_finished_by_the_next_one(monkeypatch):
    def unavailable(self, text, voice):
        raise ProviderUnavailable("away")

    with monkeypatch.context() as patch:
        patch.setattr(FakeTts, "synthesize", unavailable)
        with pytest.raises(RuntimeError, match="Dış hizmet yanıt vermedi"):
            call_command("make_demo_content")
    assert Job.objects.get().status == Job.Status.FAILED
    call_command("make_demo_content")
    assert [story.status for story in Story.objects.all()] == [Story.Status.PUBLISHED] * 2


def test_a_second_run_keeps_the_stories_and_publishes_a_new_version():
    call_command("make_demo_content")
    before = {story.pk: story.public_id for story in Story.objects.all()}
    first = json.loads(current().model_dump_json())
    call_command("make_demo_content")
    second = json.loads(current().model_dump_json())
    assert {story.pk: story.public_id for story in Story.objects.all()} == before
    assert (first["version"], second["version"]) == (1, 2)
    assert (first["units"], first["stories"]) == (second["units"], second["stories"])


def test_a_language_with_voices_of_its_own_gets_no_other():
    language = Course.objects.get(code="en-tr").learning_language
    voice = make_voice(language=language, is_default=True)
    call_command("make_demo_content")
    assert list(Voice.objects.all()) == [voice]
    assert [entry.code for entry in current().voices] == [voice.code]


@pytest.mark.parametrize("setting", ["LLM_PROVIDER", "TTS_PROVIDER"])
def test_examples_are_never_made_with_a_real_provider(settings, setting):
    setattr(settings, setting, "azure")
    with pytest.raises(CommandError):
        call_command("make_demo_content")
    assert not Story.objects.exists()
