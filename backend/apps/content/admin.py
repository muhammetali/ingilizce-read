from django.contrib import admin
from django.db.models import Count

from apps.core.admin import ReadOnlyMixin
from apps.curriculum.models import Unit, UnitText

from . import models


class UnitTextInline(admin.TabularInline):
    model = UnitText
    extra = 0


class UnitStoryInline(ReadOnlyMixin, admin.TabularInline):
    model = models.Story
    fields = readonly_fields = ("order", "title", "status")
    show_change_link = True


@admin.register(Unit)
class UnitAdmin(admin.ModelAdmin):
    """Lives here and not in `curriculum`, which knows nothing about stories."""

    list_display = ("title", "level", "order", "story_count", "is_published")
    list_filter = ("level",)
    list_select_related = ("level",)
    readonly_fields = ("public_id",)
    inlines = (UnitTextInline, UnitStoryInline)

    def get_queryset(self, request):
        return super().get_queryset(request).annotate(story_count=Count("stories"))

    @admin.display(description="hikâye sayısı", ordering="story_count")
    def story_count(self, unit):
        return unit.story_count


class StoryTextInline(admin.TabularInline):
    model = models.StoryText
    extra = 0


@admin.register(models.Story)
class StoryAdmin(admin.ModelAdmin):
    list_display = ("title", "unit", "order", "status", "word_count")
    list_filter = ("status", "unit__level", "unit")
    list_select_related = ("unit",)
    search_fields = ("title",)
    autocomplete_fields = ("target_lexemes",)
    readonly_fields = ("public_id", "status", "word_count", "sentence_count")
    inlines = (StoryTextInline,)
