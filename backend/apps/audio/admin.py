from django.contrib import admin

from . import models


@admin.register(models.Voice)
class VoiceAdmin(admin.ModelAdmin):
    list_display = ("code", "display_name", "language", "gender", "provider", "is_default", "is_active")
    list_select_related = ("language",)
