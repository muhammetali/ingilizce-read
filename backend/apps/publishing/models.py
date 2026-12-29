"""What has been published: the files of each story, and the catalogs that point to them.

A published file never changes, so these records are only ever added. Hashes are whole SHA-256 values;
file names and the references inside packages carry their first 16 digits.
"""

from django.conf import settings
from django.core.validators import MinValueValidator
from django.db import models
from django.db.models import Q

from apps.audio.models import Voice
from apps.content.models import Story
from apps.core.models import TimeStampedModel
from apps.curriculum.models import Course, Language


def _hash(label: str) -> models.CharField:
    return models.CharField(f"{label} özeti", max_length=64)


def _path(label: str) -> models.CharField:
    return models.CharField(f"{label} yolu", max_length=200)


def _bytes(label: str) -> models.PositiveBigIntegerField:
    return models.PositiveBigIntegerField(f"{label} boyutu")


class StoryPack(TimeStampedModel):
    story = models.ForeignKey(Story, models.PROTECT, related_name="packs", verbose_name="hikâye")
    base_hash = _hash("temel katman")
    base_path = _path("temel katman")
    base_bytes = _bytes("temel katman")

    class Meta:
        verbose_name = "hikâye paketi"
        verbose_name_plural = "hikâye paketleri"
        constraints = (models.UniqueConstraint(fields=("story", "base_hash"), name="story_pack_content"),)

    def __str__(self):
        return self.base_path


class SupportPack(TimeStampedModel):
    story = models.ForeignKey(Story, models.PROTECT, related_name="support_packs", verbose_name="hikâye")
    language = models.ForeignKey(Language, models.PROTECT, related_name="+", verbose_name="destek dili")
    base_hash = _hash("temel katman")
    content_hash = _hash("destek katmanı")
    path = _path("destek katmanı")
    bytes = _bytes("destek katmanı")

    class Meta:
        verbose_name = "destek paketi"
        verbose_name_plural = "destek paketleri"
        constraints = (
            models.UniqueConstraint(fields=("story", "language", "content_hash"), name="support_pack_content"),
        )

    def __str__(self):
        return self.path


class AudioPack(TimeStampedModel):
    story = models.ForeignKey(Story, models.PROTECT, related_name="audio_packs", verbose_name="hikâye")
    voice = models.ForeignKey(Voice, models.PROTECT, related_name="+", verbose_name="ses")
    duration_ms = models.PositiveIntegerField("süre (ms)")
    audio_hash = _hash("hikâye sesi")
    audio_path = _path("hikâye sesi")
    audio_bytes = _bytes("hikâye sesi")
    timings_hash = _hash("zamanlar")
    timings_path = _path("zamanlar")
    timings_bytes = _bytes("zamanlar")
    words_audio_hash = _hash("kelime sesleri")
    words_audio_path = _path("kelime sesleri")
    words_audio_bytes = _bytes("kelime sesleri")
    words_hash = _hash("kelime kayıtlarının yerleri")
    words_path = _path("kelime kayıtlarının yerleri")
    words_bytes = _bytes("kelime kayıtlarının yerleri")

    class Meta:
        verbose_name = "ses paketi"
        verbose_name_plural = "ses paketleri"
        constraints = (
            # The other two files name the sound they belong to, so their hashes cover all four.
            models.UniqueConstraint(fields=("story", "voice", "timings_hash", "words_hash"), name="audio_pack_content"),
        )

    def __str__(self):
        return self.audio_path


class Release(TimeStampedModel):
    """One published catalog of a course. Phones read the current one."""

    course = models.ForeignKey(Course, models.PROTECT, related_name="releases", verbose_name="kurs")
    version = models.PositiveIntegerField("sürüm", validators=[MinValueValidator(1)])
    manifest_path = _path("katalog")
    manifest_hash = _hash("katalog")
    manifest = models.JSONField("katalog")
    is_current = models.BooleanField("geçerli", default=False)
    notes = models.TextField("notlar", blank=True)
    created_by = models.ForeignKey(
        settings.AUTH_USER_MODEL, models.SET_NULL, related_name="+", verbose_name="yayınlayan", null=True, blank=True
    )

    class Meta:
        verbose_name = "yayın"
        verbose_name_plural = "yayınlar"
        ordering = ("course", "-version")
        constraints = (
            models.UniqueConstraint(fields=("course", "version"), name="release_version"),
            models.UniqueConstraint(fields=("course",), condition=Q(is_current=True), name="release_one_current"),
        )

    def __str__(self):
        return f"{self.course} {self.version}"
