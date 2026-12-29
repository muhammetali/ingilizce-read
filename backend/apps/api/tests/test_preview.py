from pathlib import Path

import pytest

from apps.api.models import StaffToken
from apps.api.services import issue_token
from apps.content.models import Story, StoryText
from apps.curriculum.tests.factories import make_language
from apps.publishing.models import Release
from apps.publishing.packages import build_story
from apps.publishing.schemas import BaseLayer, CatalogManifest, SupportLayer, Timings, WordClips
from apps.publishing.tests.factories import make_course, make_course_unit, make_ready_story

pytestmark = pytest.mark.django_db


@pytest.fixture
def course():
    return make_course()


@pytest.fixture
def unit(course):
    return make_course_unit(course)


@pytest.fixture
def story(course, unit):
    return make_ready_story(course, unit, status=Story.Status.IN_REVIEW)


@pytest.fixture
def ask(client, admin_user):
    """Asks like the preview mode of the app, with a token of the staff."""
    header = {"Authorization": f"Bearer {issue_token(StaffToken(user=admin_user, name='Phone'))}"}
    return lambda path, **query: client.get(path, query, headers=header)


@pytest.fixture
def address(course, story):
    """The address of the story and what to ask for."""
    voice = story.narrations.get().voice.code
    return f"/v1/preview/stories/{story.public_id}", {"support": course.support_language.code, "voice": voice}


def body(response) -> bytes:
    """What a streaming answer sends. The test client closes it at the end."""
    return b"".join(response.streaming_content)


def test_the_catalog_has_the_stories_that_readers_do_not_see_yet(ask, course, unit, story, settings):
    make_ready_story(course, unit, order=2)
    make_ready_story(course, make_course_unit(course, is_published=False))
    make_ready_story(course, unit, order=3, status=Story.Status.DRAFT)
    make_ready_story(course, unit, order=4, status=Story.Status.ARCHIVED)
    response = ask("/v1/preview/catalog", course=course.code)
    assert response.status_code == 200, response.content
    manifest = CatalogManifest.model_validate(response.json())
    assert [entry.order for entry in manifest.stories] == [1, 2, 1]
    assert response["Cache-Control"] == "no-store"
    assert not Release.objects.exists()
    assert not Path(settings.PUBLISH_DIR).exists()
    story.refresh_from_db()
    assert story.status == Story.Status.IN_REVIEW


def test_every_address_of_the_catalog_answers(ask, course, story):
    files = ask("/v1/preview/catalog", course=course.code).json()["stories"][0]["files"]
    narration = files["narrations"].popitem()[1]
    layers = [files["base"], files["support"], narration["timings"], narration["words"]]
    for ref in layers:
        assert ask(ref["path"]).json()["base"]["story_id"] == str(story.public_id)
    for ref in (narration["audio"], narration["words_audio"]):
        assert len(body(ask(ref["path"]))) == ref["bytes"]


def test_a_story_is_what_publishing_would_write(ask, course, story, address):
    path, query = address
    response = ask(path, **query)
    assert response.status_code == 200, response.content
    answer = response.json()
    package = build_story(story, course.support_language, [story.narrations.get().voice])
    assert answer["base"]["schema"] == 1
    assert BaseLayer.model_validate(answer["base"]) == package.base
    assert SupportLayer.model_validate(answer["support"]) == package.support
    assert Timings.model_validate(answer["timings"]) == package.narrations[0].timings
    assert WordClips.model_validate(answer["words"]) == package.narrations[0].words
    assert response["Cache-Control"] == "no-store"


def test_the_sounds_of_a_story_can_be_fetched(ask, story, address):
    path, query = address
    answer = ask(path, **query).json()
    narration = story.narrations.get()
    for name, file in (("audio_url", narration.file), ("words_audio_url", narration.words_file)):
        response = ask(answer[name])
        assert response["Content-Type"] == "audio/mp4"
        with file.open("rb") as source:
            assert body(response) == source.read()


@pytest.mark.parametrize("header", [{}, {"Authorization": "Bearer wrong"}, {"Authorization": "Basic wrong"}])
def test_without_a_token_nothing_opens(client, course, address, header):
    path, query = address
    for page, values in (
        ("/v1/preview/catalog", {"course": course.code}),
        (path, query),
        (f"{path}/{query['voice']}/audio", {}),
        ("/v1/preview/catalog", {"course": "no-such-course"}),
    ):
        response = client.get(page, values, headers=header)
        assert response.status_code == 401
        assert response.json()["error"]["code"] == "unauthorized"


def test_being_logged_in_to_the_panel_is_not_enough(admin_client, course, story):
    assert admin_client.get("/v1/preview/catalog", {"course": course.code}).status_code == 401


def test_what_does_not_exist_is_not_found(ask, story, address):
    path, query = address
    unknown = "00000000-0000-4000-8000-000000000000"
    foreign = make_ready_story(other := make_course(), make_course_unit(other)).narrations.get().voice.code
    for page, values in (
        ("/v1/preview/catalog", {"course": "no-such-course"}),
        (f"/v1/preview/stories/{unknown}", query),
        (path, query | {"voice": "no-such-voice"}),
        (path, query | {"voice": foreign}),
        (path, query | {"support": "no-such-language"}),
        (f"{path}/{foreign}/audio", {}),
    ):
        response = ask(page, **values)
        assert (response.status_code, response.json()["error"]["code"]) == (404, "not_found"), page


def test_an_archived_story_is_not_found(ask, story, address):
    Story.objects.filter(pk=story.pk).update(status=Story.Status.ARCHIVED)
    path, query = address
    assert ask(path, **query).status_code == 404


def test_a_story_that_is_not_finished_says_what_is_missing(ask, course, story, address):
    StoryText.objects.all().delete()
    path, query = address
    for response in (ask(path, **query), ask("/v1/preview/catalog", course=course.code)):
        assert response.status_code == 409
        assert response.json()["error"]["code"] == "not_ready"
        assert "1 hikâye başlığı" in response.json()["error"]["message"]


def test_a_lost_sound_file_is_named(ask, story, address):
    path, query = address
    file = story.narrations.get().file
    file.storage.delete(file.name)
    response = ask(f"{path}/{query['voice']}/audio")
    assert (response.status_code, response.json()["error"]["code"]) == (409, "not_ready")


def test_a_question_that_makes_no_sense_is_refused(ask, address):
    path, query = address
    for page, values in ((path, {}), (f"{path}/{query['voice']}/video", {})):
        response = ask(page, **values)
        assert (response.status_code, response.json()["error"]["code"]) == (422, "invalid_request")
    assert "support" in ask(path).json()["error"]["message"]


def test_another_support_language_needs_its_own_texts(ask, address):
    path, query = address
    response = ask(path, **query | {"support": make_language(name="Deutsch").code})
    assert response.status_code == 409
    assert "Deutsch için eksik" in response.json()["error"]["message"]
