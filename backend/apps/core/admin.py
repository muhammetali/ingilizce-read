from collections.abc import Callable, Iterable

from django.contrib import admin, messages
from django.core.exceptions import ValidationError
from django.db.models import Model
from django.http import HttpRequest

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


def change_each(request: HttpRequest, records: Iterable[Model], change: Callable[[Model], object], done: str) -> None:
    """For the actions of a list: tell for every record that it was changed, or why it could not be."""
    for record in records:
        try:
            change(record)
        except ValidationError as error:
            messages.error(request, " ".join(error.messages))
        else:
            messages.success(request, f"“{record}” {done}.")
