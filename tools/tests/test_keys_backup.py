import io
import subprocess
import tarfile
from pathlib import Path

import pytest

import keys_backup
from keys_backup import contents, member, place, pointed_at

KEY = "AGE-SECRET-KEY-PQ-1EXAMPLE"
HALF = b"age1example\n"


class Computer:
    """A home folder with the project in it, a clipboard, and a lock that needs no program."""

    def __init__(self, folder: Path, monkeypatch: pytest.MonkeyPatch) -> None:
        self.monkeypatch = monkeypatch
        self.clipboard = ""
        self.move_to(folder)
        monkeypatch.setattr(keys_backup, "new_key", lambda: (KEY, HALF.decode().strip()))
        monkeypatch.setattr(keys_backup, "locked", lambda data, recipient: recipient.read_bytes() + data)
        monkeypatch.setattr(keys_backup, "opened", self._opened)
        monkeypatch.setattr(keys_backup, "to_clipboard", self._copy)
        monkeypatch.setattr(keys_backup, "from_clipboard", lambda: self.clipboard)
        monkeypatch.setattr(keys_backup.getpass, "getpass", lambda prompt: "")
        monkeypatch.setattr(keys_backup.shutil, "which", lambda name: name)

    def move_to(self, folder: Path) -> None:
        self.home = folder / "home"
        self.repo = self.home / "work/litline"
        self.bundle = self.home / "litline-keys/litline-keys.age"
        self.monkeypatch.setenv("HOME", str(self.home))
        self.monkeypatch.setattr(keys_backup, "HOME", self.home)
        self.monkeypatch.setattr(keys_backup, "REPO", self.repo)

    def write(self, files: dict[str, bytes]) -> None:
        for name, content in files.items():
            path = self.home / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(content)

    def _copy(self, text: str) -> None:
        self.clipboard = text

    @staticmethod
    def _opened(bundle: Path, key: str) -> bytes:
        if key != KEY:
            raise subprocess.CalledProcessError(1, "age")
        return bundle.read_bytes().removeprefix(HALF)


@pytest.fixture
def computer(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> Computer:
    computer = Computer(tmp_path / "old", monkeypatch)
    computer.write(
        {
            "work/litline/.env": b"SETTING=one\n",
            "work/litline/.mcp-secrets.env": b"TOKEN=abc\nP8_PATH=~/vault/AuthKey.p8\nSSH_KEY_PATH='~/.ssh/id'\n",
            "work/litline/mobile/env/prod.json": b"{}",
            "litline-keys/upload.jks": bytes(range(256)),
            "vault/AuthKey.p8": b"p8",
            ".ssh/id": b"ssh",
        }
    )
    (computer.home / ".ssh/id").chmod(0o600)
    return computer


def test_the_first_backup_makes_a_key_that_is_only_on_the_clipboard(
    computer: Computer, capsys: pytest.CaptureFixture[str]
) -> None:
    assert keys_backup.main(["backup"]) == 0
    assert computer.clipboard == KEY
    shown = capsys.readouterr()
    assert KEY not in shown.out + shown.err
    assert "repo/.env" in shown.out
    assert "home/.ssh/id" in shown.out, "a key that the settings name"
    assert "env/dev.json" in shown.out, "a file of the list that is missing here is told"
    assert not [path for path in computer.home.rglob("*") if path.is_file() and KEY.encode() in path.read_bytes()]


def test_a_later_backup_needs_no_key(computer: Computer, monkeypatch: pytest.MonkeyPatch) -> None:
    keys_backup.main(["backup"])
    computer.clipboard = "something else"
    monkeypatch.setattr(keys_backup, "new_key", lambda: pytest.fail("a second key"))
    computer.write({"work/litline/.env": b"SETTING=two\n"})
    assert keys_backup.main(["backup"]) == 0
    assert computer.clipboard == "something else"
    assert contents(computer.bundle.read_bytes().removeprefix(HALF))["repo/.env"][1] == b"SETTING=two\n"


def test_the_check_proves_that_the_key_opens_what_is_here_now(
    computer: Computer, capsys: pytest.CaptureFixture[str]
) -> None:
    keys_backup.main(["backup"])
    assert keys_backup.main(["check"]) == 0
    assert computer.clipboard == "", "the key does not stay on the clipboard"

    computer.write({"work/litline/.env": b"SETTING=two\n", "work/litline/.mcp.json": b"{}"})
    computer.clipboard = KEY
    capsys.readouterr()
    assert keys_backup.main(["check"]) == 1
    told = capsys.readouterr().err
    assert "repo/.env has changed" in told
    assert "repo/.mcp.json is not in the backup" in told


@pytest.mark.parametrize("clipboard", ["AGE-SECRET-KEY-PQ-1OTHER", "something else", ""])
def test_without_the_key_nothing_opens(computer: Computer, clipboard: str) -> None:
    keys_backup.main(["backup"])
    computer.clipboard = clipboard
    assert keys_backup.main(["check"]) == 1
    assert keys_backup.main(["restore", str(computer.bundle)]) == 1


def test_a_typed_key_opens_it_too(computer: Computer, monkeypatch: pytest.MonkeyPatch) -> None:
    keys_backup.main(["backup"])
    computer.clipboard = "something else"
    monkeypatch.setattr(keys_backup.getpass, "getpass", lambda prompt: f" {KEY}\n")
    assert keys_backup.main(["check"]) == 0
    assert computer.clipboard == "something else"


def test_a_new_computer_gets_every_file_back(computer: Computer, tmp_path: Path) -> None:
    keys_backup.main(["backup"])
    old, bundle = computer.home, computer.bundle
    computer.move_to(tmp_path / "new")

    assert keys_backup.main(["restore", str(bundle)]) == 0
    saved = [
        ".ssh/id",
        "vault/AuthKey.p8",
        "litline-keys/upload.jks",
        "work/litline/.env",
        "work/litline/.mcp-secrets.env",
    ]
    for name in saved:
        assert (computer.home / name).read_bytes() == (old / name).read_bytes(), name
    assert (computer.home / ".ssh/id").stat().st_mode & 0o777 == 0o600
    assert (computer.home / ".ssh").stat().st_mode & 0o777 == 0o700


def test_restoring_never_overwrites(computer: Computer, capsys: pytest.CaptureFixture[str]) -> None:
    keys_backup.main(["backup"])
    computer.write({"work/litline/.env": b"SETTING=newer\n"})
    (computer.home / "litline-keys/upload.jks").unlink()
    computer.clipboard = KEY
    capsys.readouterr()

    assert keys_backup.main(["restore", str(computer.bundle)]) == 1
    assert (computer.repo / ".env").read_bytes() == b"SETTING=newer\n"
    assert (computer.home / "litline-keys/upload.jks").read_bytes() == bytes(range(256))
    shown = capsys.readouterr()
    assert "1 of 6 files" in shown.out
    assert str(computer.repo / ".env") in shown.err


def test_the_keys_that_the_settings_name_are_saved_too(computer: Computer) -> None:
    lines = (
        "# a note",
        "TOKEN=abc",
        "EMPTY=",
        "A=~/vault/AuthKey.p8",
        f'B="{computer.home}/.ssh/id"',
        "C=~/vault",
        "D=~/gone",
    )
    settings = "\n".join([*lines, f"E=/{'x' * 5000}"])
    assert pointed_at(settings) == [computer.home / "vault/AuthKey.p8", computer.home / ".ssh/id"]


def test_a_file_finds_its_place_on_another_computer(tmp_path: Path) -> None:
    repo, home = tmp_path / "home/work/litline", tmp_path / "home"
    assert member(repo / "mobile/env/prod.json", repo, home) == "repo/mobile/env/prod.json"
    assert member(home / ".ssh/id", repo, home) == "home/.ssh/id"
    assert place("repo/mobile/env/prod.json", Path("/other/litline"), Path("/other")) == Path(
        "/other/litline/mobile/env/prod.json"
    )
    with pytest.raises(ValueError, match="cannot put it back"):
        member(tmp_path / "elsewhere/key", repo, home)


@pytest.mark.parametrize(
    "name", ["repo/../../etc/passwd", "home/a/../../b", "etc/passwd", "home", "repo/", "home//etc/passwd"]
)
def test_a_backup_cannot_write_outside_of_its_two_folders(name: str, tmp_path: Path) -> None:
    with pytest.raises(ValueError, match="no place"):
        place(name, tmp_path / "litline", tmp_path)


def test_a_backup_holds_only_files() -> None:
    stream = io.BytesIO()
    with tarfile.open(fileobj=stream, mode="w:gz") as archive:
        link = tarfile.TarInfo("home/.ssh/id")
        link.type, link.linkname = tarfile.SYMTYPE, "/etc/passwd"
        archive.addfile(link)
    with pytest.raises(ValueError, match="not a file"):
        contents(stream.getvalue())


def test_the_program_that_locks_is_asked_for(computer: Computer, monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(keys_backup.shutil, "which", lambda name: None)
    assert keys_backup.main(["backup"]) == 1
    assert not computer.bundle.exists()
