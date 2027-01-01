"""Whether the files that the database names are there. It is asked after a backup was put back."""

from collections.abc import Iterator

from django.apps import apps
from django.core.files.storage import Storage
from django.db.models import FileField

from .files import measure
from .models import AudioPack, Release, StoryPack, SupportPack
from .storage import publish_storage

PUBLISHED = (
    (StoryPack, ("base",)),
    (AudioPack, ("audio", "timings", "words_audio", "words")),
    (Release, ("manifest",)),
)


def broken_files() -> Iterator[str]:
    """What is wrong, a line for each file. Published files are read, for they have a hash; sounds are looked up."""
    for storage, name in _sounds():
        if not storage.exists(name):
            yield f"{name} is missing."
    published = publish_storage()
    for path, digest in sorted(set(_published())):
        if not published.exists(path):
            yield f"{path} is missing."
        else:
            with published.open(path) as stored:
                if measure(stored)[0] != digest:
                    yield f"{path} is not what was published."


def _sounds() -> Iterator[tuple[Storage, str]]:
    """Every file that a record names, and where it is kept. A record that gets a file later is found by itself."""
    for model in apps.get_models():
        for field in model._meta.fields:
            if isinstance(field, FileField):
                for name in model.objects.exclude(**{field.name: ""}).values_list(field.name, flat=True):
                    yield field.storage, name


def _published() -> Iterator[tuple[str, str]]:
    for model, names in PUBLISHED:
        for name in names:
            yield from model.objects.values_list(f"{name}_path", f"{name}_hash")
    yield from SupportPack.objects.values_list("path", "content_hash")
