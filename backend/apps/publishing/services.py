"""Publishing a course, and going back to an earlier catalog.

Files first, then the catalog, and `current.json` last: until it changes, readers keep what they have.
The records are written before it in the same transaction, so a failure leaves both sides as they were: also one
after the pointer was written, for the two files that change in place are then put back (`_InPlace`).
"""

import io
import logging
from collections.abc import Iterator
from contextlib import contextmanager
from dataclasses import dataclass
from datetime import UTC, datetime
from typing import BinaryIO
from uuid import UUID

from django.core.exceptions import ValidationError
from django.db import transaction
from django.db.models import Max, QuerySet

from apps.audio.models import Narration, Voice
from apps.content.models import Story
from apps.content.services import change_status
from apps.curriculum.models import Course, Language, Level, LevelText, Unit, UnitText

from . import schemas
from .files import (
    AUDIO,
    COURSE_INDEX_PATH,
    JSON,
    PublishedFile,
    canonical_json,
    catalog_file,
    measure,
    pointer_path,
    sha256,
    text_file,
)
from .models import AudioPack, Release, StoryPack, SupportPack
from .packages import PackageError, StoryPackage, build_story
from .storage import PublishStorage, publish_storage

logger = logging.getLogger(__name__)


class PublishError(Exception):
    """The published files are not as they should be."""


@dataclass(frozen=True)
class PublishResult:
    release: Release
    skipped: dict[Story, str]
    """Stories that could not be built, and why. If they were published before, their old files stay in use."""


@dataclass(frozen=True)
class Changes:
    """What publishing now would change for the readers. Stories are named by their titles."""

    new: list[str]
    updated: list[str]
    removed: list[str]
    kept: list[str]
    """Being corrected, or not possible to build: readers keep the files they have."""
    skipped: dict[Story, str]
    is_same: bool
    """Not even a text of a level or a unit is different."""


def publish_course(
    course: Course, *, user=None, notes: str = "", storage: PublishStorage | None = None
) -> PublishResult:
    """Publish every approved story of a course and make the new catalog the current one."""
    with _all_or_nothing(storage or publish_storage()) as in_place:
        course = _locked(course)
        manifest, packages, skipped = _next_catalog(course)
        catalog = catalog_file(course.code, manifest.version, canonical_json(manifest))
        for package in packages.values():
            for file in package.files:
                _write(in_place.storage, file)
            _record(package, course.support_language)
            if package.story.status != Story.Status.PUBLISHED:
                change_status(package.story, Story.Status.PUBLISHED)
        release = Release.objects.create(
            course=course,
            version=manifest.version,
            manifest_path=catalog.path,
            manifest_hash=catalog.ref.sha256,
            manifest=manifest.model_dump(mode="json", by_alias=True),
            notes=notes,
            created_by=user,
        )
        _switch_to(release, in_place)
    logger.info("published %s: %d stories, %d skipped", release, len(manifest.stories), len(skipped))
    return PublishResult(release, skipped)


def make_current(release: Release, *, storage: PublishStorage | None = None) -> None:
    """Go back (or forward) to a catalog that was published before. No file is deleted."""
    with _all_or_nothing(storage or publish_storage()) as in_place:
        _locked(release.course)
        release.refresh_from_db(fields=("is_current",))
        if release.is_current:
            raise ValidationError(f"“{release}” zaten geçerli.")
        _switch_to(release, in_place)
    logger.info("switched to %s", release)


class _InPlace:
    """The two files that change in place, written so that they can be put back.

    Readers see such a write at once, and the records are kept only when the transaction ends. Whatever fails in
    between takes the records away again, and then these files have to say what they said before.
    """

    def __init__(self, storage: PublishStorage):
        self.storage = storage
        self._before: dict[str, bytes | None] = {}

    def write(self, path: str, data: bytes) -> None:
        before = self.storage.read(path) if self.storage.exists(path) else None
        self.storage.write(path, io.BytesIO(data), content_type=JSON)
        self._before.setdefault(path, before)

    def put_back(self) -> None:
        """The last one written first: the pointer before the list."""
        for path, data in reversed(self._before.items()):
            try:
                if data is None:
                    self.storage.delete(path)
                else:
                    self.storage.write(path, io.BytesIO(data), content_type=JSON)
            except Exception:
                logger.exception("%s could not be put back; the next publication writes it anew", path)


@contextmanager
def _all_or_nothing(storage: PublishStorage) -> Iterator[_InPlace]:
    """The records and what readers see change together, or neither does.

    The transaction ends in here, so that records which cannot be kept are noticed too. A caller that wraps this in
    a transaction of its own ends it later, where nothing can be put back any more.
    """
    in_place = _InPlace(storage)
    try:
        with transaction.atomic():
            yield in_place
    except BaseException:
        in_place.put_back()
        raise


def planned_changes(course: Course) -> Changes:
    """Compares what `publish_course` would publish with what readers have. Writes nothing."""
    manifest, packages, skipped = _next_catalog(course)
    current = _current_manifest(course)
    old = {story.id: story for story in current.stories} if current else {}
    entries = {story.id: story for story in manifest.stories}
    outside = {"version", "generated_at"}
    return Changes(
        new=[entry.title for key, entry in entries.items() if key not in old],
        updated=[entry.title for key, entry in entries.items() if key in old and entry != old[key]],
        removed=[entry.title for key, entry in old.items() if key not in entries],
        kept=[entry.title for key, entry in entries.items() if key not in packages],
        skipped=skipped,
        is_same=current is not None and manifest.model_dump(exclude=outside) == current.model_dump(exclude=outside),
    )


def preview_catalog(course: Course) -> schemas.CatalogManifest:
    """The catalog as it would be with every story that can be built, also those under review. Writes nothing."""
    stories = _stories(course)
    packages, skipped = _build_packages(course, stories.exclude(status=Story.Status.DRAFT))
    entries = _story_entries(stories, packages, {})
    if not entries:
        raise ValidationError(_nothing_to_show("Önizlenecek", skipped))
    return _manifest(course, _next_version(course), entries)


def preview_story(public_id: UUID, *, support: str, voice: str) -> StoryPackage:
    """One story that readers may not see yet, with one voice, as it would be published. Writes nothing.

    What is not there raises the `DoesNotExist` of its record; a story that is not finished, `PackageError`.
    """
    story = _previewed(public_id)
    language = Language.objects.get(code=support)
    speaker = Voice.objects.get(code=voice, language=story.language)
    return build_story(story, language, [speaker])


def preview_sound(public_id: UUID, *, voice: str, words: bool) -> tuple[BinaryIO, str]:
    """A sound of such a story, opened, and its kind of content: the narration, or the words one by one."""
    narration = Narration.objects.get(story=_previewed(public_id), voice__code=voice)
    file = narration.words_file if words else narration.file
    return file.open("rb"), AUDIO


def _previewed(public_id: UUID) -> Story:
    stories = Story.objects.exclude(status=Story.Status.ARCHIVED).select_related("unit__level__language")
    return stories.get(public_id=public_id)


def _next_catalog(course: Course) -> tuple[schemas.CatalogManifest, dict[UUID, StoryPackage], dict[Story, str]]:
    """The catalog that would be published now, the stories built for it, and those that could not be."""
    stories = _stories(course).filter(unit__is_published=True)
    ready = stories.filter(status__in=(Story.Status.APPROVED, Story.Status.PUBLISHED))
    packages, skipped = _build_packages(course, ready)
    current = _current_manifest(course)
    in_use = {story.id: story for story in current.stories} if current else {}
    entries = _story_entries(stories, packages, in_use)
    if not entries:
        raise ValidationError(_nothing_to_show("Yayınlanacak", skipped))
    return _manifest(course, _next_version(course), entries), packages, skipped


def _nothing_to_show(what: str, skipped: dict[Story, str]) -> str:
    reasons = " ".join(f"{story}: {reason}" for story, reason in skipped.items())
    return f"{what} hikâye yok. {reasons}".strip()


def _next_version(course: Course) -> int:
    return 1 + (course.releases.aggregate(last=Max("version"))["last"] or 0)


def _locked(course: Course) -> Course:
    """The stored course. One publication at a time, of any course: they share `courses.json`."""
    courses = Course.objects.select_for_update(of=("self",)).select_related("learning_language", "support_language")
    return next(each for each in courses.order_by("pk") if each.pk == course.pk)


def _build_packages(course: Course, stories: QuerySet[Story]) -> tuple[dict[UUID, StoryPackage], dict[Story, str]]:
    voices = list(Voice.objects.filter(language=course.learning_language, is_active=True))
    if not voices:
        raise ValidationError("Bu dilin etkin bir sesi yok.")
    packages, skipped = {}, {}
    for story in stories:
        try:
            packages[story.public_id] = build_story(story, course.support_language, voices)
        except PackageError as error:
            skipped[story] = str(error)
    return packages, skipped


def _stories(course: Course) -> QuerySet[Story]:
    return (
        Story.objects.filter(unit__level__language=course.learning_language)
        .exclude(status=Story.Status.ARCHIVED)
        .select_related("unit__level")
        .order_by("unit__level__order", "unit__order", "order")
    )


def _current_manifest(course: Course) -> schemas.CatalogManifest | None:
    """What readers have now."""
    release = course.releases.filter(is_current=True).first()
    return schemas.CatalogManifest.model_validate(release.manifest) if release else None


def _story_entries(
    stories: QuerySet[Story], packages: dict[UUID, StoryPackage], in_use: dict[UUID, schemas.CatalogStory]
) -> list[schemas.CatalogStory]:
    """The stories of the new catalog. One that is being corrected keeps the files readers already have."""
    entries = []
    for story in stories:
        place = {"unit": story.unit.public_id, "order": story.order, "level": story.unit.level.code}
        if package := packages.get(story.public_id):
            entries.append(
                schemas.CatalogStory(
                    id=story.public_id,
                    title=story.title,
                    title_support=package.support.title,
                    word_count=story.word_count,
                    sentence_count=story.sentence_count,
                    new_lexemes=package.new_lexemes,
                    files=_files(package),
                    **place,
                )
            )
        elif old := in_use.get(story.public_id):
            entries.append(old.model_copy(update=place))
    return entries


def _files(package: StoryPackage) -> schemas.StoryFiles:
    return schemas.StoryFiles(
        base=package.base_file.ref,
        support=package.support_file.ref,
        narrations={
            narration.voice.code: schemas.NarrationFiles(
                duration_ms=narration.timings.duration_ms,
                audio=narration.audio_file.ref,
                timings=narration.timings_file.ref,
                words_audio=narration.words_audio_file.ref,
                words=narration.words_file.ref,
            )
            for narration in package.narrations
        },
    )


def _manifest(course: Course, version: int, entries: list[schemas.CatalogStory]) -> schemas.CatalogManifest:
    support = course.support_language
    levels = []
    for level in Level.objects.filter(language=course.learning_language).order_by("order"):
        text = _text(level, support)
        levels.append(
            schemas.CatalogLevel(
                code=level.code,
                order=level.order,
                title=text.title,
                description=text.description,
                sample=level.sample_text,
            )
        )
    stories: dict[UUID, list[UUID]] = {}
    for entry in entries:
        stories.setdefault(entry.unit, []).append(entry.id)
    units = []
    for unit in Unit.objects.filter(public_id__in=stories).select_related("level").order_by("level__order", "order"):
        text = _text(unit, support)
        units.append(
            schemas.CatalogUnit(
                id=unit.public_id,
                level=unit.level.code,
                order=unit.order,
                title=unit.title,
                title_support=text.title,
                summary=text.summary,
                stories=stories[unit.public_id],
            )
        )
    # A story that kept its old files may still speak with a voice that is switched off by now.
    codes = {code for entry in entries for code in entry.files.narrations}
    voices = Voice.objects.filter(language=course.learning_language, code__in=codes).order_by("code")
    return schemas.CatalogManifest(
        course=course.code,
        version=version,
        generated_at=datetime.now(UTC).replace(microsecond=0),
        learning_language=course.learning_language.code,
        support_language=support.code,
        voices=[
            schemas.CatalogVoice(
                code=voice.code,
                name=voice.display_name,
                accent=voice.accent,
                gender=voice.gender,
                is_default=voice.is_default,
            )
            for voice in voices
        ],
        levels=levels,
        units=units,
        stories=entries,
    )


def _text(record: Level | Unit, language: Language) -> LevelText | UnitText:
    text = record.texts.filter(language=language).first()
    if text is None:
        raise ValidationError(f"“{record}” kaydının {language.name} metni eksik.")
    return text


def _record(package: StoryPackage, language: Language) -> None:
    """Remember the published files. The same content is remembered once."""
    base, support = package.base_file.ref, package.support_file.ref
    StoryPack.objects.get_or_create(
        story=package.story, base_hash=base.sha256, defaults={"base_path": base.path, "base_bytes": base.bytes}
    )
    SupportPack.objects.get_or_create(
        story=package.story,
        language=language,
        content_hash=support.sha256,
        defaults={"base_hash": base.sha256, "path": support.path, "bytes": support.bytes},
    )
    for narration in package.narrations:
        values = {}
        for name in ("audio", "timings", "words_audio", "words"):
            ref = getattr(narration, f"{name}_file").ref
            values |= {f"{name}_hash": ref.sha256, f"{name}_path": ref.path, f"{name}_bytes": ref.bytes}
        AudioPack.objects.get_or_create(
            story=package.story,
            voice=narration.voice,
            timings_hash=values.pop("timings_hash"),
            words_hash=values.pop("words_hash"),
            defaults={"duration_ms": narration.timings.duration_ms, **values},
        )


def _switch_to(release: Release, in_place: _InPlace) -> None:
    """Make a release the current one: its catalog is in place, the records say so, and the pointer moves last."""
    storage = in_place.storage
    data = canonical_json(release.manifest)
    if sha256(data) != release.manifest_hash:
        raise PublishError(f"The stored catalog of {release} is not the one that was published.")
    catalog = text_file(release.manifest_path, data)
    _write(storage, catalog)

    release.course.releases.filter(is_current=True).exclude(pk=release.pk).update(is_current=False)
    release.is_current = True
    release.save(update_fields=("is_current", "updated_at"))

    index = canonical_json(_course_index())
    if not storage.exists(COURSE_INDEX_PATH) or storage.read(COURSE_INDEX_PATH) != index:
        in_place.write(COURSE_INDEX_PATH, index)
    pointer = schemas.CatalogPointer(course=release.course.code, version=release.version, manifest=catalog.ref)
    in_place.write(pointer_path(release.course.code), canonical_json(pointer))


def _course_index() -> schemas.CourseIndex:
    courses = Course.objects.filter(is_published=True, releases__is_current=True).select_related(
        "learning_language", "support_language"
    )
    return schemas.CourseIndex(
        courses=[
            schemas.CourseEntry(
                code=course.code,
                learning_language=course.learning_language.code,
                support_language=course.support_language.code,
                title=course.title,
                current=pointer_path(course.code),
            )
            for course in courses.order_by("code")
        ]
    )


def _write(storage: PublishStorage, file: PublishedFile) -> None:
    """Put a file that never changes in place, unless it is there already, and read it back."""
    if _is_stored(storage, file):
        return
    with file.open() as source:
        storage.write(file.path, source, content_type=file.content_type)
    if not _is_stored(storage, file):
        raise PublishError(f"{file.path} was not stored as it was written.")


def _is_stored(storage: PublishStorage, file: PublishedFile) -> bool:
    """Whether the storage holds the file whole and unharmed. Both sides are read part by part, neither is held."""
    if not storage.exists(file.path):
        return False
    with storage.open(file.path) as stored:
        return measure(stored) == (file.ref.sha256, file.ref.bytes)
