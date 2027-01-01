"""Where published files go. Every other module sees `PublishStorage` only."""

import os
import tempfile
from pathlib import Path
from typing import Protocol

from django.conf import settings
from django.core.exceptions import ImproperlyConfigured


class PublishStorage(Protocol):
    """Paths are relative to the public address of the content and use `/`."""

    def exists(self, path: str) -> bool: ...

    def read(self, path: str) -> bytes: ...

    def write(self, path: str, data: bytes, *, content_type: str) -> None:
        """Afterwards readers see the whole file; until then they see the old one or none.

        How long a reader may keep a file is not said here: the server that publishes the files says it, by their
        names (infra/caddy/Caddyfile, held by `make caddy-test`). Only two names stand for a content that changes.
        """


class FilesystemStorage:
    """A folder that a web server publishes. The server gives a file its kind of content by its name."""

    def __init__(self, root: Path):
        self.root = root.resolve()

    def exists(self, path: str) -> bool:
        return self._file(path).is_file()

    def read(self, path: str) -> bytes:
        return self._file(path).read_bytes()

    def write(self, path: str, data: bytes, *, content_type: str) -> None:
        target = self._file(path)
        target.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.NamedTemporaryFile(dir=target.parent, prefix=".", delete=False) as file:
            try:
                file.write(data)
                file.flush()
                os.fsync(file.fileno())
                os.chmod(file.name, 0o644)
                os.replace(file.name, target)
            except BaseException:
                os.unlink(file.name)
                raise

    def _file(self, path: str) -> Path:
        file = (self.root / path).resolve()
        if not file.is_relative_to(self.root) or file == self.root:
            raise ValueError(f"{path!r} is not a file of the published folder.")
        return file


def publish_storage() -> PublishStorage:
    """The storage the settings choose. They accept no kind that has no class here."""
    if settings.PUBLISH_STORAGE == "filesystem":
        return FilesystemStorage(Path(settings.PUBLISH_DIR))
    raise ImproperlyConfigured(f"The settings accept the storage {settings.PUBLISH_STORAGE!r}, which nobody wrote.")
