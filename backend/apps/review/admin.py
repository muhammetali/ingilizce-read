"""The screens of the panel that start jobs: a story from its note to its approval, and a course as it is published.

They live here and not with their models, which know nothing about jobs and reports.
"""

from functools import partial

from django import forms
from django.contrib import admin, messages
from django.contrib.admin.helpers import ACTION_CHECKBOX_NAME
from django.core.exceptions import PermissionDenied, ValidationError
from django.db import transaction
from django.db.models import Max, OuterRef, Subquery
from django.shortcuts import get_object_or_404, redirect
from django.template.response import TemplateResponse
from django.urls import path, reverse
from django.utils.html import format_html

from apps.audio.services import delete_unused_files
from apps.content.models import Story, StoryText
from apps.content.services import change_status
from apps.core.admin import ReadOnlyMixin, change_each
from apps.curriculum.models import Course
from apps.pipeline.models import Job, ValidationReport
from apps.pipeline.services import start_production, start_publishing
from apps.publishing.models import Release
from apps.publishing.services import planned_changes

from .views import urls


class StoryTextInline(ReadOnlyMixin, admin.TabularInline):
    model = StoryText
    fields = ("language", "title")


@admin.register(Story)
class StoryAdmin(admin.ModelAdmin):
    list_display = ("__str__", "unit", "order", "status", "word_count", "check_result", "last_job", "review_link")
    list_filter = ("status", "unit__level", "unit")
    list_select_related = ("unit",)
    search_fields = ("title", "brief")
    autocomplete_fields = ("target_lexemes",)
    fields = ("unit", "order", "brief", "target_lexemes", "review_notes")
    written_fields = (
        "title",
        "summary",
        "status",
        "word_count",
        "sentence_count",
        "check_result",
        "last_job",
        "review_link",
    )
    readonly_fields = (*written_fields, "public_id")
    actions = ("produce", "archive")

    def get_urls(self):
        return [*urls(), *super().get_urls()]

    def get_fields(self, request, obj=None):
        return (*self.fields, *self.readonly_fields) if obj else self.fields

    def get_inlines(self, request, obj):
        return (StoryTextInline,) if obj else ()

    def get_queryset(self, request):
        reports = ValidationReport.objects.filter(story=OuterRef("pk"))
        jobs = Job.objects.filter(story=OuterRef("pk"))
        return (
            super()
            .get_queryset(request)
            .annotate(
                passed=Subquery(reports.values("passed")[:1]),
                job_id=Subquery(jobs.values("pk")[:1]),
                job_kind=Subquery(jobs.values("kind")[:1]),
                job_status=Subquery(jobs.values("status")[:1]),
            )
        )

    @admin.display(description="İnceleme")
    def review_link(self, story):
        if not story.sentence_count:
            return None
        return format_html('<a href="{}">İnceleme sayfasını aç</a>', reverse("admin:review_story", args=[story.pk]))

    def get_form(self, request, obj=None, **kwargs):
        form = super().get_form(request, obj, **kwargs)
        if order := form.base_fields.get("order"):
            order.required = False
            order.help_text = "Ünite içinde. Boş bırakılırsa sona eklenir."
        return form

    def save_model(self, request, obj, form, change):
        if obj.order is None:
            obj.order = 1 + (obj.unit.stories.exclude(pk=obj.pk).aggregate(last=Max("order"))["last"] or 0)
        super().save_model(request, obj, form, change)

    def delete_model(self, request, obj):
        self.delete_queryset(request, Story.objects.filter(pk=obj.pk))

    def delete_queryset(self, request, queryset):
        stories = list(queryset)
        super().delete_queryset(request, queryset)
        for story in stories:
            transaction.on_commit(partial(delete_unused_files, story))

    @admin.display(description="denetim", boolean=True)
    def check_result(self, story):
        return story.passed

    @admin.display(description="son iş")
    def last_job(self, story):
        if story.job_id is None:
            return None
        address = reverse("admin:pipeline_job_change", args=[story.job_id])
        kind, status = Job.Kind(story.job_kind).label, Job.Status(story.job_status).label
        return format_html('<a href="{}">{}: {}</a>', address, kind, status)

    @admin.action(description="Üret", permissions=("change",))
    def produce(self, request, stories):
        written = [story for story in stories if story.sentence_count]
        if written and "confirmed" not in request.POST:
            context = {
                **self.admin_site.each_context(request),
                "title": "Baştan üretilsin mi?",
                "opts": self.opts,
                "stories": stories,
                "written": written,
                "checkbox": ACTION_CHECKBOX_NAME,
            }
            return TemplateResponse(request, "review/confirm_production.html", context)
        change_each(request, stories, lambda story: start_production(story, request.user), "üretim sırasında")
        return None

    @admin.action(description="Arşivle", permissions=("change",))
    def archive(self, request, stories):
        change_each(request, stories, lambda story: change_status(story, Story.Status.ARCHIVED), "arşivlendi")


class ReleaseNotesForm(forms.ModelForm):
    class Meta:
        model = Release
        fields = ("notes",)
        widgets = {"notes": forms.Textarea(attrs={"rows": 2})}  # noqa: RUF012


@admin.register(Course)
class CourseAdmin(admin.ModelAdmin):
    list_display = ("code", "title", "learning_language", "support_language", "is_published", "publish_link")
    list_select_related = ("learning_language", "support_language")

    def get_urls(self):
        view = self.admin_site.admin_view(self.publish_view)
        return [path("<int:pk>/publish/", view, name="review_publish"), *super().get_urls()]

    @admin.display(description="yayın")
    def publish_link(self, course):
        return format_html('<a href="{}">Yayınla</a>', reverse("admin:review_publish", args=[course.pk]))

    def publish_view(self, request, pk):
        """First shows what would change for the readers; a job publishes it."""
        if not request.user.has_perm("publishing.add_release"):
            raise PermissionDenied
        course = get_object_or_404(Course.objects.select_related("learning_language", "support_language"), pk=pk)
        form = ReleaseNotesForm(request.POST or None)
        if request.method == "POST" and form.is_valid():
            try:
                job = start_publishing(course, form.cleaned_data["notes"], request.user)
            except ValidationError as error:
                messages.error(request, " ".join(error.messages))
            else:
                messages.success(request, "Yayın sıraya alındı; bitince burada görünür.")
                return redirect("admin:pipeline_job_change", job.pk)
        changes, problem = None, ""
        try:
            changes = planned_changes(course)
        except ValidationError as error:
            problem = " ".join(error.messages)
        context = {
            **self.admin_site.each_context(request),
            "title": f"“{course.title}” yayınlansın mı?",
            "opts": self.opts,
            "course": course,
            "changes": changes,
            "problem": problem,
            "form": form,
        }
        return TemplateResponse(request, "review/publish_course.html", context)
