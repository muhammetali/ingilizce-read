"""Published files: how they are written, named and compared.

The texts are bytes in memory. A sound is opened and read part by part wherever it is needed: a course has many of
them, and none is ever held whole.
"""

import hashlib
import io
import json
from collections.abc import Callable
from dataclasses import dataclass, field
from typing import Any, BinaryIO

from .schemas import POINTER_PATH, Document, FileRef

JSON = "application/json"
AUDIO = "audio/mp4"

COURSE_INDEX_PATH = "v1/courses.json"


def canonical_json(data: Document | dict[str, Any]) -> bytes:
    """The same data always gives the same bytes, and so the same hash and the same file name."""
    if isinstance(data, Document):
        data = data.model_dump(mode="json", by_alias=True)
    return json.dumps(data, sort_keys=True, separators=(",", ":"), ensure_ascii=False).encode()


PART = 64 * 1024
"""As much of a file as is read at once."""


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def measure(source: BinaryIO) -> tuple[str, int]:
    """The SHA-256 and the size of what can be read from here on, taken part by part."""
    digest, size = hashlib.sha256(), 0
    while part := source.read(PART):
        digest.update(part)
        size += len(part)
    return digest.hexdigest(), size


def short(digest: str) -> str:
    return digest[:16]


def pointer_path(course: str) -> str:
    return POINTER_PATH.format(course=course)


@dataclass(frozen=True)
class PublishedFile:
    """Where a file goes, what it must hold, and how to read that from its start."""

    path: str
    ref: FileRef = field(hash=False)
    content_type: str
    open: Callable[[], BinaryIO] = field(repr=False, compare=False)

    @property
    def data(self) -> bytes:
        """All of it at once: for a text, which is small. A publication reads part by part (`open`)."""
        with self.open() as source:
            return source.read()


def text_file(path: str, data: bytes) -> PublishedFile:
    ref = FileRef(path=path, sha256=sha256(data), bytes=len(data))
    return PublishedFile(path, ref, JSON, lambda: io.BytesIO(data))


def story_file(story_id: object, name: str, data: bytes) -> PublishedFile:
    return text_file(f"v1/stories/{story_id}/{name}-{short(sha256(data))}.json", data)


def sound_file(story_id: object, name: str, open_sound: Callable[[], BinaryIO]) -> PublishedFile:
    """A sound that stays where it is: it is read once now for its hash, and again when it is published."""
    with open_sound() as source:
        digest, size = measure(source)
    if not size:
        raise ValueError("There is nothing in this sound.")
    path = f"v1/stories/{story_id}/{name}-{short(digest)}.m4a"
    return PublishedFile(path, FileRef(path=path, sha256=digest, bytes=size), AUDIO, open_sound)


def catalog_file(course: str, version: int, data: bytes) -> PublishedFile:
    return text_file(f"v1/courses/{course}/catalog/{version:06d}-{short(sha256(data))}.json", data)
