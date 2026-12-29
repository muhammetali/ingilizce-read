from django.contrib import admin

from apps.core.admin import ReadOnlyMixin

from . import models


@admin.register(models.Release)
class ReleaseAdmin(ReadOnlyMixin, admin.ModelAdmin):
    list_display = ("__str__", "course", "version", "created_at", "is_current")
    list_filter = ("course",)
    list_select_related = ("course",)
