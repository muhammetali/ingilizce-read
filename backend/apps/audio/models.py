"""The voices, and the sounds made with them. The files are working files; publishing copies what it needs."""

from django.core.validators import MinValueValidator
from django.db import models
from django.db.models import Q

from apps.content.models import Sentence, Story
from apps.core.models import TimeStampedModel
from apps.core.storage import work_storage
from apps.curriculum.models import Language


class Voice(TimeStampedModel):
    class Gender(models.TextChoices):
        FEMALE = "female", "kadın"
        MALE = "male", "erkek"

    class Provider(models.TextChoices):
        KOKORO = "kokoro", "Kokoro"
        FAKE = "fake", "deneme"

    code = models.SlugField(
        "kod", unique=True, help_text="Yayınlanan dosya adlarında geçer; bir yayın kullandıktan sonra değişmez."
    )
    language = models.ForeignKey(Language, models.PROTECT, related_name="voices", verbose_name="dil")
    display_name = models.CharField("ad", max_length=40)
    accent = models.CharField("aksan", max_length=35, help_text="Bölgesiyle birlikte BCP 47 dil kodu.")
    gender = models.CharField("cinsiyet", max_length=6, choices=Gender)
    provider = models.CharField("sağlayıcı", max_length=10, choices=Provider)
    provider_voice = models.CharField("sağlayıcıdaki ses adı", max_length=80)
    rate = models.DecimalField(
        "konuşma hızı",
        max_digits=3,
        decimal_places=2,
        default=1,
        validators=[MinValueValidator(0.5)],
        help_text="Sağlayıcıya verilen hız; 1 olağan hızdır.",
    )
    is_default = models.BooleanField("varsayılan", default=False)
    is_active = models.BooleanField("etkin", default=True, help_text="Her hikâye bütün etkin seslerle seslendirilir.")
    sample = models.FileField("örnek", storage=work_storage, max_length=200, blank=True, editable=False)

    class Meta:
        verbose_name = "ses"
        verbose_name_plural = "sesler"
        ordering = ("language", "code")
        constraints = (
            models.UniqueConstraint(
                fields=("language",),
                condition=Q(is_default=True),
                name="voice_one_default",
                violation_error_message="Bu dilin zaten bir varsayılan sesi var; önce onu değiştirin.",
            ),
            models.CheckConstraint(
                condition=Q(is_default=False) | Q(is_active=True),
                name="voice_default_is_active",
                violation_error_message="Varsayılan ses etkin olmalı.",
            ),
        )

    def __str__(self):
        return self.code


class SentenceAudio(TimeStampedModel):
    class TimingSource(models.TextChoices):
        ENGINE = "engine", "motor"
        ALIGNER = "aligner", "hizalama"
        INTERPOLATED = "interpolated", "tahmin"

    sentence = models.ForeignKey(Sentence, models.CASCADE, related_name="audios", verbose_name="cümle")
    voice = models.ForeignKey(Voice, models.PROTECT, related_name="+", verbose_name="ses")
    input_hash = models.CharField("girdi özeti", max_length=64)
    file = models.FileField("dosya", storage=work_storage, max_length=200)
    duration_ms = models.PositiveIntegerField("süre (ms)")
    timings = models.JSONField("zamanlar", help_text="[kelime, başlangıç, bitiş] listesi; cümle sesinin başına göre.")
    timing_source = models.CharField("zaman kaynağı", max_length=12, choices=TimingSource)
    pronunciations = models.JSONField(
        "okunuşlar", default=list, help_text="Her kelimenin tek başına okunuşu; kaydı kelime kayıtlarındadır."
    )
    needs_review = models.BooleanField(
        "dinlenmeli", default=False, help_text="Zamanlar ya da bir kelimenin okunuşu güvenilir değil."
    )

    class Meta:
        verbose_name = "cümle sesi"
        verbose_name_plural = "cümle sesleri"
        constraints = (models.UniqueConstraint(fields=("sentence", "voice"), name="sentence_audio_voice"),)

    def __str__(self):
        return f"{self.voice}: {self.sentence}"


class WordRecording(TimeStampedModel):
    """One word spoken alone. Words that sound the same share it, also across stories."""

    voice = models.ForeignKey(Voice, models.PROTECT, related_name="word_recordings", verbose_name="ses")
    pronunciation = models.CharField("okunuş", max_length=120)
    input_hash = models.CharField("girdi özeti", max_length=64)
    file = models.FileField("dosya", storage=work_storage, max_length=200)
    duration_ms = models.PositiveIntegerField("süre (ms)")

    class Meta:
        verbose_name = "kelime kaydı"
        verbose_name_plural = "kelime kayıtları"
        constraints = (models.UniqueConstraint(fields=("voice", "pronunciation"), name="word_recording_pronunciation"),)

    def __str__(self):
        return f"{self.voice}: {self.pronunciation}"


class Narration(TimeStampedModel):
    """A whole story in one voice, together with the recordings of its words."""

    story = models.ForeignKey(Story, models.CASCADE, related_name="narrations", verbose_name="hikâye")
    voice = models.ForeignKey(Voice, models.PROTECT, related_name="+", verbose_name="ses")
    file = models.FileField("hikâye sesi", storage=work_storage, max_length=200)
    duration_ms = models.PositiveIntegerField("süre (ms)")
    timings = models.JSONField("zamanlar", help_text="Hikâye sesinin başına göre.")
    words_file = models.FileField("kelime sesleri", storage=work_storage, max_length=200)
    words = models.JSONField("kelime kayıtlarının yerleri")
    input_hash = models.CharField("girdi özeti", max_length=64)

    class Meta:
        verbose_name = "seslendirme"
        verbose_name_plural = "seslendirmeler"
        constraints = (models.UniqueConstraint(fields=("story", "voice"), name="narration_voice"),)

    def __str__(self):
        return f"{self.voice}: {self.story}"
