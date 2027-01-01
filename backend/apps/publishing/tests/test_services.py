import io
import json

import pytest
from django.core.exceptions import ValidationError
from django.db import OperationalError, connection

from apps.audio.models import Voice
from apps.audio.tests.factories import make_voice
from apps.content.models import Story, TokenGloss
from apps.content.services import change_status
from apps.curriculum.models import UnitText
from apps.publishing.files import COURSE_INDEX_PATH, pointer_path, sha256, short
from apps.publishing.models import AudioPack, Release, StoryPack, SupportPack
from apps.publishing.schemas import CatalogManifest, CatalogPointer, CourseIndex
from apps.publishing.services import PublishError, make_current, planned_changes, publish_course
from apps.publishing.storage import FilesystemStorage

from .factories import make_course, make_course_unit, make_ready_story

pytestmark = pytest.mark.django_db


class Recorder(FilesystemStorage):
    """Remembers what was written, and can break at one write: for that write alone, or from then on."""

    def __init__(self, root):
        super().__init__(root)
        self.writes, self.types, self.break_at, self.stays_down = [], {}, None, False

    def write(self, path, source, *, content_type):
        if self.break_at == len(self.writes):
            if not self.stays_down:
                self.break_at = None
            raise OSError("the connection is gone")
        super().write(path, source, content_type=content_type)
        self.writes.append(path)
        self.types[path] = content_type


@pytest.fixture
def storage(tmp_path):
    return Recorder(tmp_path)


@pytest.fixture
def course():
    return make_course()


@pytest.fixture
def unit(course):
    return make_course_unit(course)


@pytest.fixture
def story(course, unit):
    return make_ready_story(course, unit)


def current(storage, course) -> CatalogManifest:
    """The catalog as a phone gets it: through the pointer, comparing the hash."""
    pointer = CatalogPointer.model_validate_json(storage.read(pointer_path(course.code)))
    data = storage.read(pointer.manifest.path)
    assert (sha256(data), len(data)) == (pointer.manifest.sha256, pointer.manifest.bytes)
    manifest = CatalogManifest.model_validate_json(data)
    assert manifest.version == pointer.version
    for entry in manifest.stories:
        narrations = entry.files.narrations.values()
        refs = [ref for part in narrations for ref in (part.audio, part.timings, part.words_audio, part.words)]
        for ref in (entry.files.base, entry.files.support, *refs):
            assert sha256(storage.read(ref.path)) == ref.sha256
    return manifest


def test_an_approved_story_reaches_the_readers(storage, course, unit, story):
    result = publish_course(course, notes="First", storage=storage)
    manifest = current(storage, course)
    assert (manifest.version, manifest.course, result.skipped) == (1, course.code, {})
    assert [(item.id, item.level, item.stories) for item in manifest.units] == [
        (unit.public_id, unit.level.code, [story.public_id])
    ]
    entry = manifest.stories[0]
    assert (entry.title, entry.title_support, entry.word_count) == ("The Wrong Bus", "Yanlış otobüs", 8)
    assert [voice.is_default for voice in manifest.voices] == [True]
    story.refresh_from_db()
    assert story.status == Story.Status.PUBLISHED
    release = Release.objects.get()
    assert (release.is_current, release.notes, release.manifest["version"]) == (True, "First", 1)
    assert [model.objects.count() for model in (StoryPack, SupportPack, AudioPack)] == [1, 1, 1]


def test_the_pointer_is_written_last_and_everything_else_before_it(storage, course, story):
    publish_course(course, storage=storage)
    kinds = [path.split("/")[1] if "stories" in path else path.rsplit("/", 1)[1][:7] for path in storage.writes]
    assert kinds == ["stories"] * 6 + ["000001-", "courses", "current"]


def test_only_two_files_change_in_place_and_every_other_is_named_by_what_is_in_it(storage, course, story):
    """The server keeps a file for a year when its name is not one of the two (infra/caddy, `make caddy-test`)."""
    publish_course(course, storage=storage)
    in_place = {path for path in storage.writes if short(sha256(storage.read(path))) not in path}
    assert in_place == {pointer_path(course.code), COURSE_INDEX_PATH}
    assert len(storage.writes) == 9
    assert {kind for path, kind in storage.types.items() if path.endswith(".m4a")} == {"audio/mp4"}
    assert {kind for path, kind in storage.types.items() if path.endswith(".json")} == {"application/json"}


def test_publishing_again_writes_only_what_is_new(storage, course, story):
    publish_course(course, storage=storage)
    storage.writes.clear()
    TokenGloss.objects.filter(token__sentence__story=story, token__index=0).update(gloss="Deniz (özel ad)")
    publish_course(course, storage=storage)
    names = [path.rsplit("/", 1)[1].split("-")[0] for path in storage.writes]
    assert names == ["support", "000002", "current.json"]
    assert current(storage, course).version == 2
    assert Release.objects.get(is_current=True).version == 2
    assert [model.objects.count() for model in (StoryPack, SupportPack, AudioPack)] == [1, 2, 1]


def test_a_failure_at_any_moment_leaves_the_readers_and_the_records_as_they_were(storage, course, unit, story):
    publish_course(course, storage=storage)
    before = storage.read(pointer_path(course.code))
    second = make_ready_story(course, unit, order=2)
    type(course).objects.filter(pk=course.pk).update(title="New title")  # so that courses.json changes too
    for moment in range(9):
        storage.writes.clear()
        storage.break_at = moment
        for path in storage.root.rglob("*"):
            if path.is_file() and (str(second.public_id) in str(path) or "000002" in path.name):
                path.unlink()
        storage.root.joinpath(COURSE_INDEX_PATH).write_bytes(b"{}")
        with pytest.raises(OSError, match="connection is gone"):
            publish_course(course, storage=storage)
        assert storage.read(pointer_path(course.code)) == before
        # The list of the courses is the other file that readers see at once: it holds what it held before.
        assert storage.read(COURSE_INDEX_PATH) == b"{}", moment
        assert [release.version for release in Release.objects.filter(is_current=True)] == [1]
        second.refresh_from_db()
        assert second.status == Story.Status.APPROVED
    storage.break_at = None
    publish_course(course, storage=storage)
    assert len(current(storage, course).stories) == 2
    assert CourseIndex.model_validate_json(storage.read(COURSE_INDEX_PATH)).courses[0].title == "New title"


def test_a_first_publication_that_fails_at_the_pointer_leaves_no_list_with_the_course(storage, course, story):
    """The list would name a course whose pointer is not there."""
    storage.break_at = 8
    with pytest.raises(OSError, match="connection is gone"):
        publish_course(course, storage=storage)
    assert storage.writes[-1] == COURSE_INDEX_PATH
    assert not storage.exists(COURSE_INDEX_PATH)
    assert not storage.exists(pointer_path(course.code))
    assert not Release.objects.exists()


def lose_the_records_once(monkeypatch):
    """The database fails when the outermost block of what follows is to be kept, as a lost connection would."""
    opened, lost = [], []
    savepoint, keep = connection.savepoint, connection.savepoint_commit

    def remember():
        opened.append(savepoint())
        return opened[-1]

    def refuse(sid):
        if sid == opened[0] and not lost:
            lost.append(sid)
            raise OperationalError("the database is gone")
        keep(sid)

    monkeypatch.setattr(connection, "savepoint", remember)
    monkeypatch.setattr(connection, "savepoint_commit", refuse)
    return lost


@pytest.mark.parametrize("go_back", [False, True], ids=["a publication", "going back"])
def test_records_that_cannot_be_kept_take_the_pointer_and_the_list_back(
    storage, course, unit, story, monkeypatch, go_back
):
    """The pointer is written before the records are kept. If they are not kept, readers get back what they had."""
    first = publish_course(course, storage=storage).release
    if go_back:
        publish_course(course, storage=storage)
    else:
        make_ready_story(course, unit, order=2)
    in_place = (pointer_path(course.code), COURSE_INDEX_PATH)
    before = {path: storage.read(path) for path in in_place}
    type(course).objects.filter(pk=course.pk).update(title="New title")
    lost = lose_the_records_once(monkeypatch)
    with pytest.raises(OperationalError, match="database is gone"):
        make_current(first, storage=storage) if go_back else publish_course(course, storage=storage)
    assert len(lost) == 1
    assert set(storage.writes[-4:]) == set(in_place)  # written, and written back
    assert {path: storage.read(path) for path in in_place} == before
    assert Release.objects.get(is_current=True).version == (2 if go_back else 1)
    monkeypatch.undo()
    make_current(first, storage=storage) if go_back else publish_course(course, storage=storage)
    assert current(storage, course).version == (1 if go_back else 2)
    assert CourseIndex.model_validate_json(storage.read(COURSE_INDEX_PATH)).courses[0].title == "New title"


def test_a_first_publication_whose_records_cannot_be_kept_takes_its_pointer_away(storage, course, story, monkeypatch):
    lose_the_records_once(monkeypatch)
    with pytest.raises(OperationalError, match="database is gone"):
        publish_course(course, storage=storage)
    assert not storage.exists(pointer_path(course.code))
    assert not storage.exists(COURSE_INDEX_PATH)
    assert not Release.objects.exists()


def test_a_storage_that_stays_down_fails_with_its_first_error_and_the_next_publication_mends_it(
    storage, course, unit, story, caplog
):
    publish_course(course, storage=storage)
    before = storage.read(pointer_path(course.code))
    make_ready_story(course, unit, order=2)
    type(course).objects.filter(pk=course.pk).update(title="New title")
    storage.writes.clear()
    storage.break_at, storage.stays_down = 8, True
    with pytest.raises(OSError, match="connection is gone"):
        publish_course(course, storage=storage)
    # The list could not be put back, and that is said; the pointer never moved and the records are as before.
    assert f"{COURSE_INDEX_PATH} could not be put back" in caplog.text
    assert storage.read(pointer_path(course.code)) == before
    assert Release.objects.get(is_current=True).version == 1
    storage.break_at = None
    publish_course(course, storage=storage)
    assert len(current(storage, course).stories) == 2
    assert CourseIndex.model_validate_json(storage.read(COURSE_INDEX_PATH)).courses[0].title == "New title"


def test_a_file_that_was_stored_wrongly_stops_the_publication(storage, course, story, monkeypatch):
    monkeypatch.setattr(storage, "open", lambda path: io.BytesIO(b"something else"))
    with pytest.raises(PublishError, match="was not stored"):
        publish_course(course, storage=storage)
    assert not storage.exists(pointer_path(course.code))
    assert not Release.objects.exists()


def test_the_next_publication_repairs_a_file_that_was_damaged(storage, course, story):
    publish_course(course, storage=storage)
    for path in storage.root.rglob("*-*.*"):
        if path.is_file():
            path.write_bytes(b"half a fi")
    publish_course(course, storage=storage)
    assert current(storage, course).version == 2


def test_going_back_turns_the_pointer_and_keeps_the_files(storage, course, unit, story):
    first = publish_course(course, storage=storage).release
    make_ready_story(course, unit, order=2)
    second = publish_course(course, storage=storage).release
    files = {path for path in storage.root.rglob("*") if path.is_file()}
    make_current(first, storage=storage)
    assert current(storage, course).version == 1
    assert Release.objects.get(is_current=True) == first
    assert {path for path in storage.root.rglob("*") if path.is_file()} == files
    make_current(second, storage=storage)
    assert len(current(storage, course).stories) == 2


def test_the_version_after_going_back_is_a_new_one(storage, course, story):
    first = publish_course(course, storage=storage).release
    publish_course(course, storage=storage)
    make_current(first, storage=storage)
    assert publish_course(course, storage=storage).release.version == 3


def test_going_back_restores_a_catalog_file_that_was_lost(storage, course, story):
    first = publish_course(course, storage=storage).release
    publish_course(course, storage=storage)
    storage.root.joinpath(first.manifest_path).unlink()
    make_current(first, storage=storage)
    assert current(storage, course).version == 1


def test_a_catalog_that_was_tampered_with_is_not_used(storage, course, story):
    first = publish_course(course, storage=storage).release
    second = publish_course(course, storage=storage).release
    first.manifest["version"] = 7
    with pytest.raises(PublishError, match="not the one"):
        make_current(first, storage=storage)
    assert current(storage, course).version == second.version


def test_a_story_that_is_being_corrected_keeps_its_old_files(storage, course, unit, story):
    publish_course(course, storage=storage)
    old = current(storage, course).stories[0]
    change_status(story, Story.Status.IN_REVIEW)
    TokenGloss.objects.filter(token__sentence__story=story).update(gloss="yarım kalmış düzeltme")
    Story.objects.filter(pk=story.pk).update(order=2)
    make_ready_story(course, unit, order=1)
    publish_course(course, storage=storage)
    stories = current(storage, course).stories
    assert [(entry.id == story.public_id, entry.order) for entry in stories] == [(False, 1), (True, 2)]
    assert stories[1].files == old.files
    story.refresh_from_db()
    assert story.status == Story.Status.IN_REVIEW


def test_a_story_that_cannot_be_built_is_reported_and_keeps_its_old_files(storage, course, unit, story):
    publish_course(course, storage=storage)
    old = current(storage, course).stories[0]
    new = make_ready_story(course, unit, order=2)
    voice = make_voice(language=course.learning_language)
    result = publish_course(course, storage=storage)
    reason = f"{voice} sesi eksik."
    assert result.skipped == {story: reason, new: reason}
    assert current(storage, course).stories == [old]
    new.refresh_from_db()
    assert new.status == Story.Status.APPROVED


def test_a_voice_that_is_switched_off_stays_while_an_old_story_speaks_with_it(storage, course, unit, story):
    publish_course(course, storage=storage)
    change_status(story, Story.Status.IN_REVIEW)
    Voice.objects.update(is_default=False, is_active=False)
    voice = make_voice(language=course.learning_language, is_default=True)
    make_ready_story(course, unit, order=2)
    publish_course(course, storage=storage)
    manifest = current(storage, course)
    assert {item.code: item.is_default for item in manifest.voices} == {
        story.narrations.get().voice.code: False,
        voice.code: True,
    }


def test_an_archived_story_leaves_the_catalog(storage, course, unit, story):
    make_ready_story(course, unit, order=2)
    publish_course(course, storage=storage)
    change_status(story, Story.Status.ARCHIVED)
    publish_course(course, storage=storage)
    assert [entry.order for entry in current(storage, course).stories] == [2]


def test_drafts_and_units_that_are_not_published_stay_inside(storage, course, unit, story):
    make_ready_story(course, unit, order=2, status=Story.Status.IN_REVIEW)
    make_ready_story(course, make_course_unit(course, is_published=False))
    other = make_course()
    make_ready_story(other, make_course_unit(other))
    publish_course(course, storage=storage)
    assert [entry.id for entry in current(storage, course).stories] == [story.public_id]


def test_an_empty_catalog_is_never_published(storage, course, unit, story):
    publish_course(course, storage=storage)
    change_status(story, Story.Status.ARCHIVED)
    with pytest.raises(ValidationError, match="Yayınlanacak hikâye yok"):
        publish_course(course, storage=storage)
    assert len(current(storage, course).stories) == 1


def test_a_missing_title_of_a_unit_stops_the_publication(storage, course, unit, story):
    UnitText.objects.filter(unit=unit).delete()
    with pytest.raises(ValidationError, match="metni eksik"):
        publish_course(course, storage=storage)
    assert storage.writes == []


def test_stories_follow_the_order_of_the_course(storage, course, unit):
    later = make_course_unit(course)
    ids = [make_ready_story(course, *place).public_id for place in ((later, 1), (unit, 2), (unit, 1))]
    publish_course(course, storage=storage)
    manifest = current(storage, course)
    assert [entry.id for entry in manifest.stories] == [ids[2], ids[1], ids[0]]
    assert [item.id for item in manifest.units] == [unit.public_id, later.public_id]


def test_the_course_list_names_the_open_courses_only(storage, course, story):
    hidden = make_course(is_published=False)
    make_ready_story(hidden, make_course_unit(hidden))
    make_course()  # open, but without a catalog
    for each in (course, hidden):
        publish_course(each, storage=storage)
    index = CourseIndex.model_validate_json(storage.read(COURSE_INDEX_PATH))
    assert [(entry.code, entry.current) for entry in index.courses] == [(course.code, pointer_path(course.code))]


def test_the_settings_choose_the_folder(settings, tmp_path, course, story):
    settings.PUBLISH_DIR = tmp_path / "other"
    publish_course(course)
    pointer = json.loads((tmp_path / "other" / pointer_path(course.code)).read_text())
    assert pointer["version"] == 1


def test_the_release_in_use_cannot_be_chosen_again(storage, course, story):
    release = publish_course(course, storage=storage).release
    storage.writes.clear()
    with pytest.raises(ValidationError, match="zaten geçerli"):
        make_current(release, storage=storage)
    assert storage.writes == []


def test_a_text_of_a_unit_is_a_change_too(course, unit, story):
    publish_course(course)
    assert planned_changes(course).is_same
    UnitText.objects.filter(unit=unit).update(summary="Başka bir özet.")
    changes = planned_changes(course)
    assert (changes.is_same, changes.new, changes.updated, changes.removed) == (False, [], [], [])
