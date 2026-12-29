from django.contrib import admin

from . import models


@admin.register(models.ConfigEntry)
class ConfigEntryAdmin(admin.ModelAdmin):
    """Keys come and go with the code; the panel changes their values."""

    list_display = ("key", "value", "description", "is_public")
    readonly_fields = ("key", "description")
    fields = ("key", "description", "value", "is_public")

    def has_add_permission(self, request):
        return False

    def has_delete_permission(self, request, obj=None):
        return False
