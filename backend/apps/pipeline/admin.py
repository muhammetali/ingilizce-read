from django.contrib import admin

from apps.core.admin import ReadOnlyMixin

from . import models


class StepRunInline(ReadOnlyMixin, admin.TabularInline):
    model = models.StepRun
    fields = ("step", "status", "was_cached", "started_at", "finished_at", "log")


@admin.register(models.Job)
class JobAdmin(ReadOnlyMixin, admin.ModelAdmin):
    list_display = ("__str__", "story", "status", "attempts", "started_at", "duration")
    list_filter = ("status", "kind")
    list_select_related = ("story",)
    inlines = (StepRunInline,)

    @admin.display(description="süre")
    def duration(self, job):
        if job.started_at and job.finished_at:
            return f"{(job.finished_at - job.started_at).total_seconds():.0f} sn"
        return None


@admin.register(models.LlmCall)
class LlmCallAdmin(ReadOnlyMixin, admin.ModelAdmin):
    list_display = ("__str__", "model", "input_tokens", "output_tokens", "cache_read_tokens", "duration_ms")
    list_filter = ("purpose",)
