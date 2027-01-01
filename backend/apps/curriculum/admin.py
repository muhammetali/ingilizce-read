"""Levels and dictionary words are in the panel of `pipeline`: their names are fixed by what is published."""

from django.contrib import admin

from . import models


class GrammarTopicTextInline(admin.TabularInline):
    model = models.GrammarTopicText
    extra = 0


@admin.register(models.Language)
class LanguageAdmin(admin.ModelAdmin):
    list_display = ("code", "name", "direction", "is_active")


@admin.register(models.GrammarTopic)
class GrammarTopicAdmin(admin.ModelAdmin):
    list_display = ("code", "title", "intro_level")
    list_filter = ("language", "intro_level")
    list_select_related = ("intro_level",)
    search_fields = ("code", "title", "texts__title")
    inlines = (GrammarTopicTextInline,)


@admin.register(models.BannedTerm)
class BannedTermAdmin(admin.ModelAdmin):
    list_display = ("term", "language", "is_active")
    list_filter = ("language", "is_active")
    list_select_related = ("language",)
    search_fields = ("term",)
