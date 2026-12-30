"""Whether the files that the database names are there. It is asked after a backup was put back."""

from collections.abc import Iterator

from apps.audio.models import Narration, SentenceAudio, Voice
from apps.core.storage import work_storage

from .files import sha256
from .models import AudioPack, Release, StoryPack, SupportPack
from .storage import publish_storage

PUBLISHED = (
    (StoryPack, ("base",)),
    (AudioPack, ("audio", "timings", "words_audio", "words")),
    (Release, ("manifest",)),
)


def broken_files() -> Iterator[str]:
    """What is wrong, a line for each file. Published files are read, for they have a hash; sounds are looked up."""
    storage = work_storage()
    for name in _sounds():
        if not storage.exists(name):
            yield f"{name} is missing."
    published = publish_storage()
    for path, digest in sorted(set(_published())):
        if not published.exists(path):
            yield f"{path} is missing."
        elif sha256(published.read(path)) != digest:
            yield f"{path} is not what was published."


def _sounds() -> Iterator[str]:
    yield from SentenceAudio.objects.values_list("file", flat=True)
    yield from Voice.objects.exclude(sample="").values_list("sample", flat=True)
    for names in Narration.objects.values_list("file", "words_file"):
        yield from names


def _published() -> Iterator[tuple[str, str]]:
    for model, names in PUBLISHED:
        for name in names:
            yield from model.objects.values_list(f"{name}_path", f"{name}_hash")
    yield from SupportPack.objects.values_list("path", "content_hash")
