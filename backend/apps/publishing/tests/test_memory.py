"""How much of a sound is held at once. A course has many sounds and the server little memory (512 MB for the panel)."""

import tracemalloc
from collections.abc import Callable

import pytest

from apps.content.models import Story
from apps.publishing.integrity import broken_files
from apps.publishing.services import planned_changes, preview_story, publish_course
from apps.publishing.storage import FilesystemStorage

from .factories import make_course, make_course_unit, make_ready_story

pytestmark = pytest.mark.django_db

PART = 1024 * 1024
SOUND = 16 * PART
# Far above what the records and the texts of a story take, and a quarter of one sound.
ROOM = SOUND // 4


@pytest.fixture
def course():
    return make_course()


@pytest.fixture
def story(course):
    """A story whose two sounds are as long as those of a real one; the test itself never holds one either."""
    story = make_ready_story(course, make_course_unit(course), status=Story.Status.APPROVED)
    narration = story.narrations.get()
    for number, file in enumerate((narration.file, narration.words_file)):
        with file.storage.open(file.name, "wb") as target:
            for _ in range(SOUND // PART):
                target.write(bytes([number + 1]) * PART)
    return story


def most_held(action: Callable[[], object]) -> int:
    """The most memory that was in use at one moment while the action ran, in bytes."""
    tracemalloc.start()
    try:
        action()
        return tracemalloc.get_traced_memory()[1]
    finally:
        tracemalloc.stop()


def test_the_page_of_a_publication_holds_no_sound(course, story):
    assert most_held(lambda: planned_changes(course)) < ROOM


def test_a_publication_holds_no_sound_and_stores_all_of_it(course, story, tmp_path):
    storage = FilesystemStorage(tmp_path)
    assert most_held(lambda: publish_course(course, storage=storage)) < ROOM
    sounds = sorted(tmp_path.rglob("*.m4a"))
    assert [file.stat().st_size for file in sounds] == [SOUND, SOUND]
    assert {file.read_bytes()[:1] + file.read_bytes()[-1:] for file in sounds} == {b"\x01\x01", b"\x02\x02"}
    # Again, when the files are there: they are compared with the sounds, and still not held.
    assert most_held(lambda: publish_course(course, storage=storage)) < ROOM
    # And once more after one of them was cut short: it is written anew.
    sounds[0].write_bytes(b"half a fi")
    assert most_held(lambda: publish_course(course, storage=storage)) < ROOM
    assert sounds[0].stat().st_size == SOUND


def test_the_preview_of_a_story_holds_no_sound(course, story):
    asked = {"support": course.support_language.code, "voice": story.narrations.get().voice.code}
    assert most_held(lambda: preview_story(story.public_id, **asked)) < ROOM


def test_the_file_check_holds_no_sound(course, story):
    publish_course(course)
    assert most_held(lambda: list(broken_files())) < ROOM
