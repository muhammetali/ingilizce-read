from django.contrib import admin, messages
from django.utils.html import format_html, format_html_join

from apps.core.admin import ReadOnlyMixin, change_each

from . import models
from .services import make_current


@admin.register(models.Release)
class ReleaseAdmin(ReadOnlyMixin, admin.ModelAdmin):
    list_display = ("__str__", "version", "created_at", "story_count", "notes", "is_current")
    list_filter = ("course",)
    list_select_related = ("course",)
    fields = ("course", "version", "is_current", "created_at", "created_by", "notes", "story_list", "manifest_path")
    readonly_fields = ("created_at", "story_list")
    actions = ("make_current",)

    def has_manage_permission(self, request):
        return request.user.has_perm("publishing.change_release")

    @admin.action(description="Geçerli yap", permissions=("manage",))
    def make_current(self, request, releases):
        if len(releases) == 1:
            change_each(request, releases, make_current, "geçerli; telefonlar bir dakika içinde bu yayını görür")
        else:
            messages.error(request, "Bir yayın seçin: okuyanlar aynı anda tek bir kataloğu görür.")

    @admin.display(description="hikâye")
    def story_count(self, release):
        return len(release.manifest["stories"])

    @admin.display(description="hikâyeler")
    def story_list(self, release):
        rows = ((story["level"], story["title"]) for story in release.manifest["stories"])
        return format_html("<ul>{}</ul>", format_html_join("", "<li>{} {}</li>", rows))
