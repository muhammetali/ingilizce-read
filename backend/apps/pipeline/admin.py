from django.contrib import admin, messages
from django.core.exceptions import PermissionDenied, ValidationError
from django.http import Http404
from django.urls import path, reverse
from django.utils.html import format_html, format_html_join

from apps.audio.models import Voice
from apps.core.admin import ReadOnlyMixin
from apps.core.files import sound_response

from . import models, queue
from .validators import Severity


@admin.register(Voice)
class VoiceAdmin(admin.ModelAdmin):
    """Lives here and not in `audio`, which knows nothing about jobs."""

    list_display = ("code", "display_name", "language", "gender", "provider", "is_default", "is_active", "player")
    list_select_related = ("language",)
    readonly_fields = ("player",)
    actions = ("make_sample",)

    def get_urls(self):
        view = self.admin_site.admin_view(self.sample_view)
        return [path("<int:pk>/sample/", view, name="audio_voice_sample"), *super().get_urls()]

    def sample_view(self, request, pk):
        voice = self.get_object(request, pk)
        if voice is None or not voice.sample:
            raise Http404
        if not self.has_view_permission(request, voice):
            raise PermissionDenied
        return sound_response(request, voice.sample)

    @admin.display(description="örnek")
    def player(self, voice):
        if not voice.sample:
            return None
        address = reverse("admin:audio_voice_sample", args=[voice.pk])
        # A new sample has a new address, so that the browser does not play the old one.
        return format_html('<audio controls preload="none" src="{}?{}"></audio>', address, voice.updated_at.timestamp())

    @admin.action(description="Örnek seslendir", permissions=("change",))
    def make_sample(self, request, voices):
        for voice in voices:
            queue.enqueue(models.Job.Kind.SAMPLE_VOICE, payload={"voice": voice.pk}, created_by=request.user)
        self.message_user(request, "Örnek sıraya alındı; bitince burada dinlenir.", messages.SUCCESS)


class StepRunInline(ReadOnlyMixin, admin.TabularInline):
    model = models.StepRun
    fields = ("step", "status", "was_cached", "started_at", "finished_at", "log")


@admin.register(models.Job)
class JobAdmin(ReadOnlyMixin, admin.ModelAdmin):
    list_display = ("__str__", "story", "status", "attempts", "started_at", "duration")
    list_filter = ("status", "kind")
    list_select_related = ("story",)
    inlines = (StepRunInline,)
    actions = ("retry", "cancel")

    def has_manage_permission(self, request):
        return request.user.has_perm("pipeline.change_job")

    @admin.action(description="Yeniden dene", permissions=("manage",))
    def retry(self, request, jobs):
        self._for_each(request, jobs, queue.retry, "yeniden sıraya alındı")

    @admin.action(description="İptal et", permissions=("manage",))
    def cancel(self, request, jobs):
        self._for_each(request, jobs, queue.cancel, "iptal edildi")

    def _for_each(self, request, jobs, change, done):
        for job in jobs:
            try:
                change(job)
            except ValidationError as error:
                self.message_user(request, " ".join(error.messages), messages.ERROR)
            else:
                self.message_user(request, f"{job} {done}.", messages.SUCCESS)

    @admin.display(description="süre")
    def duration(self, job):
        if job.started_at and job.finished_at:
            return f"{(job.finished_at - job.started_at).total_seconds():.0f} sn"
        return None


@admin.register(models.LlmCall)
class LlmCallAdmin(ReadOnlyMixin, admin.ModelAdmin):
    list_display = ("__str__", "model", "input_tokens", "output_tokens", "cache_read_tokens", "duration_ms")
    list_filter = ("purpose",)


@admin.register(models.ValidationReport)
class ValidationReportAdmin(ReadOnlyMixin, admin.ModelAdmin):
    list_display = ("story", "passed", "error_count", "warning_count", "created_at")
    list_filter = ("passed",)
    list_select_related = ("story",)
    fields = ("story", "passed", "created_at", "issue_list", "metric_list")
    readonly_fields = ("created_at", "issue_list", "metric_list")

    @admin.display(description="hata")
    def error_count(self, report):
        return self._count(report, Severity.ERROR)

    @admin.display(description="uyarı")
    def warning_count(self, report):
        return self._count(report, Severity.WARNING)

    def _count(self, report, severity):
        return sum(issue["severity"] == severity for issue in report.issues)

    @admin.display(description="sorunlar")
    def issue_list(self, report):
        labels = {Severity.ERROR: "Hata", Severity.WARNING: "Uyarı"}
        rows = (
            (
                labels[issue["severity"]],
                "Hikâye" if issue["sentence_index"] is None else f"{issue['sentence_index'] + 1}. cümle",
                issue["message"],
            )
            for issue in sorted(report.issues, key=lambda issue: list(labels).index(issue["severity"]))
        )
        return (
            format_html("<ul>{}</ul>", format_html_join("", "<li><b>{}</b>, {}: {}</li>", rows))
            if report.issues
            else None
        )

    @admin.display(description="ölçümler")
    def metric_list(self, report):
        labels = {
            "words": "Kelime",
            "sentences": "Cümle",
            "avg_sentence_words": "Cümle ortalaması",
            "known_ratio": "Bilinen kelime oranı",
            "above_level": "Seviye üstü sözcükler",
            "unknown_level": "Seviyesi bilinmeyenler",
            "names": "Özel adlar",
        }
        rows = ((label, _in_words(report.metrics[name])) for name, label in labels.items() if name in report.metrics)
        return format_html("<ul>{}</ul>", format_html_join("", "<li>{}: {}</li>", rows))


def _in_words(value):
    if isinstance(value, dict):
        return ", ".join(f"{key} ({item})" for key, item in value.items()) or "yok"
    if isinstance(value, list):
        return ", ".join(value) or "yok"
    return value
