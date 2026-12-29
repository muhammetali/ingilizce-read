import pytest
from django.db import IntegrityError, transaction
from django.db.models import ProtectedError

from apps.audio.tests.factories import make_voice
from apps.content.tests.factories import make_story
from apps.curriculum.tests.factories import make_language
from apps.publishing.models import AudioPack, StoryPack, SupportPack

from .factories import make_course, make_release

pytestmark = pytest.mark.django_db


def refuses(create, constraint):
    with pytest.raises(IntegrityError, match=constraint), transaction.atomic():
        create()


def test_a_course_has_one_current_release():
    course = make_course()
    make_release(course, 1, is_current=True)
    refuses(lambda: make_release(course, 2, is_current=True), "release_one_current")
    refuses(lambda: make_release(course, 1), "release_version")
    make_release(course, 2)
    make_release(make_course(), 1, is_current=True)


def test_the_same_content_is_recorded_once():
    story = make_story()
    base = {"story": story, "base_hash": "a" * 64}
    support = {"story": story, "language": make_language(), "base_hash": "a" * 64, "content_hash": "b" * 64}
    audio = {"story": story, "voice": make_voice(), "duration_ms": 1000}
    for name in ("audio", "timings", "words_audio", "words"):
        audio |= {f"{name}_hash": "c" * 64, f"{name}_path": name, f"{name}_bytes": 1}
    for model, values, constraint in (
        (StoryPack, base | {"base_path": "p", "base_bytes": 1}, "story_pack_content"),
        (SupportPack, support | {"path": "p", "bytes": 1}, "support_pack_content"),
        (AudioPack, audio, "audio_pack_content"),
    ):
        model.objects.create(**values)
        refuses(lambda model=model, values=values: model.objects.create(**values), constraint)


def test_a_published_story_cannot_be_deleted():
    story = make_story()
    StoryPack.objects.create(story=story, base_hash="a" * 64, base_path="p", base_bytes=1)
    with pytest.raises(ProtectedError):
        story.delete()
