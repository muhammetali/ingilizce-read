"""The work that produces stories: the queue, what each job did, and what the checks found."""

from django.conf import settings
from django.db import models
from django.db.models import Q
from django.utils import timezone

from apps.content.models import Story
from apps.core.models import TimeStampedModel
from apps.curriculum.models import Course


class Job(TimeStampedModel):
    class Kind(models.TextChoices):
        PRODUCE_STORY = "produce_story", "hikâye üretimi"
        REWRITE_SENTENCE = "rewrite_sentence", "cümle düzeltme"
        CHECK_STORY = "check_story", "denetim"
        ANNOTATE_STORY = "annotate_story", "açıklama"
        SYNTHESIZE_STORY = "synthesize_story", "seslendirme"
        SAMPLE_VOICE = "sample_voice", "ses örneği"
        PUBLISH_COURSE = "publish_course", "kurs yayını"

    class Status(models.TextChoices):
        QUEUED = "queued", "sırada"
        RUNNING = "running", "çalışıyor"
        SUCCEEDED = "succeeded", "bitti"
        FAILED = "failed", "hata verdi"
        CANCELLED = "cancelled", "iptal edildi"

    ACTIVE = (Status.QUEUED, Status.RUNNING)
    HOLDING = Q(status__in=ACTIVE) | ~Q(locked_by="")
    """The jobs that have their story or course to themselves: one that waits or works, and one that was cancelled
    while its worker was at it, until that worker has let go. Its step may still be writing."""

    kind = models.CharField("tür", max_length=24, choices=Kind)
    # A job outlives its story: its model calls are the record of what the production cost.
    story = models.ForeignKey(Story, models.SET_NULL, related_name="jobs", verbose_name="hikâye", null=True, blank=True)
    course = models.ForeignKey(Course, models.CASCADE, related_name="jobs", verbose_name="kurs", null=True, blank=True)
    payload = models.JSONField("girdi", default=dict, blank=True)
    status = models.CharField("durum", max_length=10, choices=Status, default=Status.QUEUED)
    attempts = models.PositiveSmallIntegerField("deneme", default=0)
    max_attempts = models.PositiveSmallIntegerField("en çok deneme", default=3)
    run_after = models.DateTimeField("en erken başlama", default=timezone.now)
    locked_by = models.CharField("İşçi", max_length=100, blank=True)
    locked_at = models.DateTimeField("İşçinin son sinyali", null=True, blank=True)
    started_at = models.DateTimeField("başlangıç", null=True, blank=True)
    finished_at = models.DateTimeField("bitiş", null=True, blank=True)
    error = models.TextField("hata", blank=True)
    created_by = models.ForeignKey(
        settings.AUTH_USER_MODEL, models.SET_NULL, related_name="+", verbose_name="başlatan", null=True, blank=True
    )

    class Meta:
        verbose_name = "İş"
        verbose_name_plural = "İşler"
        ordering = ("-created_at", "-id")
        indexes = (models.Index(fields=("run_after",), condition=Q(status="queued"), name="job_queue"),)
        constraints = (
            models.UniqueConstraint(
                fields=("story",), condition=Q(status__in=("queued", "running")), name="job_one_active_per_story"
            ),
            models.UniqueConstraint(
                fields=("course",), condition=Q(status__in=("queued", "running")), name="job_one_active_per_course"
            ),
        )

    def __str__(self):
        return f"{self.get_kind_display()} #{self.pk}"

    @property
    def is_holding(self) -> bool:
        """See HOLDING."""
        return self.status in self.ACTIVE or bool(self.locked_by)

    @property
    def subject(self) -> Story | Course | None:
        """What the job works on, and nothing else may work on at the same time."""
        return self.story or self.course


class StepRun(TimeStampedModel):
    class Status(models.TextChoices):
        RUNNING = "running", "çalışıyor"
        SUCCEEDED = "succeeded", "bitti"
        FAILED = "failed", "hata verdi"

    job = models.ForeignKey(Job, models.CASCADE, related_name="steps", verbose_name="İş")
    step = models.CharField("adım", max_length=40)
    status = models.CharField("durum", max_length=10, choices=Status, default=Status.RUNNING)
    input_hash = models.CharField("girdi özeti", max_length=64, blank=True)
    was_cached = models.BooleanField("hazır sonuç", default=False, help_text="Aynı girdinin eski sonucu kullanıldı.")
    started_at = models.DateTimeField("başlangıç", default=timezone.now)
    finished_at = models.DateTimeField("bitiş", null=True, blank=True)
    log = models.TextField("günlük", blank=True)

    class Meta:
        verbose_name = "adım"
        verbose_name_plural = "adımlar"
        ordering = ("job", "id")

    def __str__(self):
        return self.step


class LlmCall(TimeStampedModel):
    """One request to a language model: what it cost and what was said."""

    class Purpose(models.TextChoices):
        STORY = "story", "hikâye"
        REPAIR = "repair", "onarım"
        ANNOTATION = "annotation", "açıklama"

    job = models.ForeignKey(Job, models.PROTECT, related_name="llm_calls", verbose_name="İş")
    purpose = models.CharField("amaç", max_length=10, choices=Purpose)
    provider = models.CharField("sağlayıcı", max_length=20)
    model = models.CharField("model", max_length=60)
    input_tokens = models.PositiveIntegerField("girdi belirteci", default=0)
    output_tokens = models.PositiveIntegerField("çıktı belirteci", default=0)
    cache_read_tokens = models.PositiveIntegerField("önbellekten okunan belirteç", default=0)
    stop_reason = models.CharField("bitiş nedeni", max_length=40, blank=True)
    duration_ms = models.PositiveIntegerField("süre (ms)", default=0)
    request = models.JSONField("İstek")
    response = models.JSONField("yanıt", null=True, blank=True)

    class Meta:
        verbose_name = "model çağrısı"
        verbose_name_plural = "model çağrıları"
        ordering = ("-created_at", "-id")

    def __str__(self):
        return f"{self.get_purpose_display()} #{self.pk}"


class ValidationReport(TimeStampedModel):
    """What the checks said about a story. Each run adds one; the newest counts."""

    class Acceptance(models.TextChoices):
        FALSE_ALARM = "false_alarm", "yanlış alarm"
        TOLERATED = "tolerated", "kabul"

    story = models.ForeignKey(Story, models.CASCADE, related_name="validation_reports", verbose_name="hikâye")
    passed = models.BooleanField("geçti", help_text="Kabul edilmemiş hata yok.")
    input_hash = models.CharField("girdi özeti", max_length=64, blank=True)
    metrics = models.JSONField("ölçümler", default=dict, blank=True)
    issues = models.JSONField(
        "sorunlar",
        default=list,
        blank=True,
        help_text="Her biri: code, severity, message, sentence_index, sentence, accepted.",
    )

    class Meta:
        verbose_name = "denetim raporu"
        verbose_name_plural = "denetim raporları"
        ordering = ("-created_at", "-id")
        get_latest_by = ("created_at", "id")

    def __str__(self):
        return f"{self.story}: {'geçti' if self.passed else 'kaldı'}"
