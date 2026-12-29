from django.contrib import admin

admin.site.site_header = admin.site.site_title = "Litline"
admin.site.index_title = "Yönetim"


class ReadOnlyMixin:
    """For records that only the code writes: the panel shows them and changes nothing."""

    def has_add_permission(self, request, obj=None):
        return False

    def has_change_permission(self, request, obj=None):
        return False

    def has_delete_permission(self, request, obj=None):
        return False
