from django.contrib import admin, messages
from django.core.exceptions import ValidationError

from apps.core.admin import ReadOnlyMixin

from . import models, queue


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
