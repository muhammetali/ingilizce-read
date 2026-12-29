"""Published files as bytes: how they are written, named and compared."""

import hashlib
import json
from dataclasses import dataclass, field
from functools import cached_property
from typing import Any

from .schemas import Document, FileRef

JSON = "application/json"
AUDIO = "audio/mp4"

COURSE_INDEX_PATH = "v1/courses.json"


def canonical_json(data: Document | dict[str, Any]) -> bytes:
    """The same data always gives the same bytes, and so the same hash and the same file name."""
    if isinstance(data, Document):
        data = data.model_dump(mode="json", by_alias=True)
    return json.dumps(data, sort_keys=True, separators=(",", ":"), ensure_ascii=False).encode()


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def short(digest: str) -> str:
    return digest[:16]


POINTER_PATH = "v1/courses/{course}/current.json"
"""The one address that the app has to know; it finds every other file from there."""


def pointer_path(course: str) -> str:
    return POINTER_PATH.format(course=course)


@dataclass(frozen=True)
class PublishedFile:
    path: str
    data: bytes = field(repr=False)
    content_type: str = JSON

    @cached_property
    def ref(self) -> FileRef:
        return FileRef(path=self.path, sha256=sha256(self.data), bytes=len(self.data))


def story_file(story_id: object, name: str, data: bytes, content_type: str = JSON) -> PublishedFile:
    extension = "json" if content_type == JSON else "m4a"
    path = f"v1/stories/{story_id}/{name}-{short(sha256(data))}.{extension}"
    return PublishedFile(path, data, content_type)


def catalog_file(course: str, version: int, data: bytes) -> PublishedFile:
    return PublishedFile(f"v1/courses/{course}/catalog/{version:06d}-{short(sha256(data))}.json", data)
