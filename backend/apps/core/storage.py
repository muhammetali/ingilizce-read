"""Where working files live: sentence sounds and intermediate results. They have no public address."""

from django.conf import settings
from django.core.files.storage import FileSystemStorage


def work_storage() -> FileSystemStorage:
    return FileSystemStorage(location=settings.WORK_STORAGE_DIR)
