"""What the phones of the staff are shown before a publication: the packages of publishing, and nothing is written."""

from uuid import UUID

import pytest
from django.core.exceptions import ObjectDoesNotExist

from apps.content.models import Story, StoryText
from apps.publishing.packages import build_story
from apps.publishing.services import PackageError, preview_sound, preview_story

from .factories import make_course, make_course_unit, make_ready_story

pytestmark = pytest.mark.django_db


@pytest.fixture
def course():
    return make_course()


@pytest.fixture
def story(course):
    return make_ready_story(course, make_course_unit(course), status=Story.Status.IN_REVIEW)


@pytest.fixture
def asked(course, story):
    return {"support": course.support_language.code, "voice": story.narrations.get().voice.code}


def test_a_story_under_review_is_built_as_publishing_builds_it(course, story, asked, settings):
    package = preview_story(story.public_id, **asked)
    expected = build_story(story, course.support_language, [story.narrations.get().voice])
    assert (package.base, package.support) == (expected.base, expected.support)
    assert [narration.timings for narration in package.narrations] == [expected.narrations[0].timings]
    assert not settings.PUBLISH_DIR.exists()


def test_what_is_not_there_is_missing_and_not_an_error_of_the_server(course, story, asked):
    other = make_course()
    foreign = make_ready_story(other, make_course_unit(other)).narrations.get().voice.code
    unknown = UUID("00000000-0000-4000-8000-000000000000")
    for public_id, values in (
        (unknown, asked),
        (story.public_id, asked | {"voice": "no-such-voice"}),
        (story.public_id, asked | {"voice": foreign}),
        (story.public_id, asked | {"support": "no-such-language"}),
    ):
        with pytest.raises(ObjectDoesNotExist):
            preview_story(public_id, **values)
    with pytest.raises(ObjectDoesNotExist):
        preview_sound(story.public_id, voice=foreign, words=False)
    Story.objects.filter(pk=story.pk).update(status=Story.Status.ARCHIVED)
    with pytest.raises(ObjectDoesNotExist):
        preview_story(story.public_id, **asked)
    with pytest.raises(ObjectDoesNotExist):
        preview_sound(story.public_id, voice=asked["voice"], words=True)


def test_a_story_that_is_not_finished_says_what_is_missing(story, asked):
    StoryText.objects.all().delete()
    with pytest.raises(PackageError, match="1 hikâye başlığı"):
        preview_story(story.public_id, **asked)


def test_a_sound_is_handed_over_open_with_its_kind(story, asked):
    narration = story.narrations.get()
    for words, file in ((False, narration.file), (True, narration.words_file)):
        opened, kind = preview_sound(story.public_id, voice=asked["voice"], words=words)
        with opened, file.open("rb") as source:
            assert (opened.read(), kind) == (source.read(), "audio/mp4")


def test_a_lost_sound_file_is_not_found(story, asked):
    file = story.narrations.get().file
    file.storage.delete(file.name)
    with pytest.raises(FileNotFoundError):
        preview_sound(story.public_id, voice=asked["voice"], words=False)
