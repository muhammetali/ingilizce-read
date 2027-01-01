import io
import os

import pytest

from apps.publishing.storage import FilesystemStorage

HEADERS = {"content_type": "application/json"}


def content(data: bytes) -> io.BytesIO:
    return io.BytesIO(data)


@pytest.fixture
def storage(tmp_path):
    return FilesystemStorage(tmp_path / "publish")


def test_a_written_file_can_be_read_by_everyone(storage):
    assert not storage.exists("v1/a/b.json")
    storage.write("v1/a/b.json", content(b"one"), **HEADERS)
    storage.write("v1/a/b.json", content(b"two"), **HEADERS)
    assert storage.exists("v1/a/b.json")
    assert not storage.exists("v1/a")
    assert storage.read("v1/a/b.json") == b"two"
    with storage.open("v1/a/b.json") as stored:
        assert (stored.read(1), stored.read()) == (b"t", b"wo")
    assert (storage.root / "v1/a/b.json").stat().st_mode & 0o777 == 0o644


def test_a_deleted_file_is_gone_and_one_that_was_not_there_is_no_error(storage):
    storage.write("v1/a/b.json", content(b"one"), **HEADERS)
    storage.delete("v1/a/b.json")
    assert not storage.exists("v1/a/b.json")
    storage.delete("v1/a/b.json")
    storage.delete("v1/never/there.json")


def test_a_write_that_breaks_leaves_the_old_file_and_no_rest(storage, monkeypatch):
    storage.write("v1/current.json", content(b"old"), **HEADERS)

    def full(*_):
        raise OSError("no space left")

    monkeypatch.setattr(os, "fsync", full)
    with pytest.raises(OSError, match="no space"):
        storage.write("v1/current.json", content(b"new"), **HEADERS)
    assert storage.read("v1/current.json") == b"old"
    assert [file.name for file in (storage.root / "v1").iterdir()] == ["current.json"]


@pytest.mark.parametrize("path", ["../secret", "/etc/passwd", "v1/../../secret", "", "."])
def test_nothing_outside_the_folder_is_touched(storage, path):
    write = lambda path: storage.write(path, content(b""), **HEADERS)  # noqa: E731
    for use in (storage.exists, storage.read, storage.open, storage.delete, write):
        with pytest.raises(ValueError, match="published folder"):
            use(path)
