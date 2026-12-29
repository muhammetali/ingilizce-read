from django.contrib import admin
from django.template.response import TemplateResponse

from .models import StaffToken
from .services import issue_token


@admin.register(StaffToken)
class StaffTokenAdmin(admin.ModelAdmin):
    """Staff make tokens for themselves only, and see each one once."""

    list_display = ("name", "user", "created_at")
    list_select_related = ("user",)
    fields = ("name",)

    def has_change_permission(self, request, obj=None):
        return False

    def save_model(self, request, obj, form, change):
        obj.user = request.user
        request.new_staff_token = issue_token(obj)

    def response_add(self, request, obj, post_url_continue=None):
        # Shown on this page and not in a message: messages travel in a cookie. The panel lets no page be stored.
        context = self.admin_site.each_context(request) | {
            "opts": self.opts,
            "title": "Önizleme jetonu oluşturuldu",
            "record": obj,
            "token": request.new_staff_token,
        }
        return TemplateResponse(request, "admin/api/stafftoken/created.html", context)
