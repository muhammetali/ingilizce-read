import os

import pytest

from apps.publishing.storage import FilesystemStorage

HEADERS = {"content_type": "application/json", "cache_control": "no-store"}


@pytest.fixture
def storage(tmp_path):
    return FilesystemStorage(tmp_path / "publish")


def test_a_written_file_can_be_read_by_everyone(storage):
    assert not storage.exists("v1/a/b.json")
    storage.write("v1/a/b.json", b"one", **HEADERS)
    storage.write("v1/a/b.json", b"two", **HEADERS)
    assert storage.exists("v1/a/b.json")
    assert not storage.exists("v1/a")
    assert storage.read("v1/a/b.json") == b"two"
    assert (storage.root / "v1/a/b.json").stat().st_mode & 0o777 == 0o644


def test_a_write_that_breaks_leaves_the_old_file_and_no_rest(storage, monkeypatch):
    storage.write("v1/current.json", b"old", **HEADERS)

    def full(*_):
        raise OSError("no space left")

    monkeypatch.setattr(os, "fsync", full)
    with pytest.raises(OSError, match="no space"):
        storage.write("v1/current.json", b"new", **HEADERS)
    assert storage.read("v1/current.json") == b"old"
    assert [file.name for file in (storage.root / "v1").iterdir()] == ["current.json"]


@pytest.mark.parametrize("path", ["../secret", "/etc/passwd", "v1/../../secret", "", "."])
def test_nothing_outside_the_folder_is_touched(storage, path):
    for use in (storage.exists, storage.read, lambda path: storage.write(path, b"", **HEADERS)):
        with pytest.raises(ValueError, match="published folder"):
            use(path)
