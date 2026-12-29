from django.contrib import admin

from . import models


class LevelTextInline(admin.TabularInline):
    model = models.LevelText
    extra = 0


class GrammarTopicTextInline(admin.TabularInline):
    model = models.GrammarTopicText
    extra = 0


class LexemeGlossInline(admin.TabularInline):
    model = models.LexemeGloss
    extra = 0


class UnitTextInline(admin.TabularInline):
    model = models.UnitText
    extra = 0


@admin.register(models.Language)
class LanguageAdmin(admin.ModelAdmin):
    list_display = ("code", "name", "direction", "is_active")


@admin.register(models.Course)
class CourseAdmin(admin.ModelAdmin):
    list_display = ("code", "title", "learning_language", "support_language", "is_published")
    list_select_related = ("learning_language", "support_language")


@admin.register(models.Level)
class LevelAdmin(admin.ModelAdmin):
    list_display = (
        "code",
        "language",
        "order",
        "min_words",
        "max_words",
        "max_sentence_words",
        "max_avg_sentence_words",
        "max_new_lexemes",
        "question_count",
    )
    list_select_related = ("language",)
    inlines = (LevelTextInline,)


@admin.register(models.GrammarTopic)
class GrammarTopicAdmin(admin.ModelAdmin):
    list_display = ("code", "title", "intro_level")
    list_filter = ("language", "intro_level")
    list_select_related = ("intro_level",)
    search_fields = ("code", "title", "texts__title")
    inlines = (GrammarTopicTextInline,)


@admin.register(models.Lexeme)
class LexemeAdmin(admin.ModelAdmin):
    list_display = ("lemma", "pos", "level", "source")
    list_filter = ("language", "level", "pos")
    list_select_related = ("level",)
    search_fields = ("lemma",)
    inlines = (LexemeGlossInline,)


@admin.register(models.Unit)
class UnitAdmin(admin.ModelAdmin):
    list_display = ("title", "level", "order", "is_published")
    list_filter = ("level",)
    list_select_related = ("level",)
    readonly_fields = ("public_id",)
    inlines = (UnitTextInline,)
