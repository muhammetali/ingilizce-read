"""Keeps a copy of the keys and settings that are in no repository: `make keys-backup`, `make keys-check`,
`make keys-restore FROM=<file>`.

What a new computer needs to build the app for the shops and to reach the server goes into one file that only the key
of the backup opens (age, https://age-encryption.org). That file is made for a place outside of this computer. The key
is made once and never written to a disk here: it goes to the clipboard, for a password manager and a sheet of paper.
This computer keeps the half that only locks (~/litline-keys/backup-recipient.txt), so a later backup needs no key;
without that file the next backup gets a new key. `make keys-check` proves with the key from the clipboard that the
file opens and holds what is here now. Restoring never overwrites: a file that is there with other content stays.
"""

import getpass
import hashlib
import io
import os
import shutil
import subprocess
import sys
import tarfile
from collections.abc import Callable, Mapping
from pathlib import Path, PurePosixPath

REPO = Path(__file__).resolve().parents[1]
HOME = Path.home()
KEYS = "litline-keys"
BUNDLE = "litline-keys.age"
RECIPIENT = "backup-recipient.txt"
# The files of this folder that Git never sees.
LOCAL = (
    ".env",
    ".mcp-secrets.env",
    ".mcp.json",
    "infra/watch/.env",
    "mobile/android/key.properties",
    "mobile/env/dev.json",
    "mobile/env/prod.json",
    "mobile/ios/Flutter/Team.xcconfig",
)
# What everything for Google Play is signed with (tools/upload_key.sh), below KEYS.
UPLOAD_KEY = ("upload.jks", "key.properties")
# Its values name more files: the keys of the shops and of the server.
POINTERS = ".mcp-secrets.env"
# How every key of age begins.
KEY_START = "AGE-SECRET-KEY-"

type Held = dict[str, tuple[int, bytes]]


def pointed_at(settings: str) -> list[Path]:
    """The files that the values of an env file name."""
    values = (line.partition("=")[2].strip().strip("\"'") for line in settings.splitlines())
    paths = (Path(value).expanduser() for value in values if value)
    return [path for path in paths if path.is_absolute() and os.path.isfile(path)]


def wanted(repo: Path, home: Path) -> list[Path]:
    """Every file a backup should hold, whether it is there or not."""
    files = [repo / name for name in LOCAL] + [home / KEYS / name for name in UPLOAD_KEY]
    pointers = repo / POINTERS
    if pointers.is_file():
        files += pointed_at(pointers.read_text())
    return list(dict.fromkeys(files))


def member(path: Path, repo: Path, home: Path) -> str:
    """The name of a file in the backup: below repo/ or home/, so that it finds its place on another computer."""
    for name, folder in (("repo", repo), ("home", home)):
        if path.is_relative_to(folder):
            return f"{name}/{path.relative_to(folder).as_posix()}"
    raise ValueError(f"{path} is neither in this folder nor in the home folder: a backup cannot put it back.")


def place(name: str, repo: Path, home: Path) -> Path:
    """Where a file of the backup belongs on this computer."""
    top, _, rest = name.partition("/")
    parts = PurePosixPath(rest).parts
    if top not in ("repo", "home") or not parts or ".." in parts or PurePosixPath(rest).is_absolute():
        raise ValueError(f"{name} has no place on a computer.")
    return {"repo": repo, "home": home}[top].joinpath(*parts)


def on_this_computer(repo: Path, home: Path) -> tuple[dict[str, Path], list[Path]]:
    """The files a backup made now would hold, by their names in it, and those that are missing here."""
    files = wanted(repo, home)
    there = {member(path, repo, home): path for path in files if path.is_file()}
    return there, [path for path in files if not path.is_file()]


def pack(files: Mapping[str, Path]) -> bytes:
    stream = io.BytesIO()
    with tarfile.open(fileobj=stream, mode="w:gz", dereference=True) as archive:
        for name, path in sorted(files.items()):
            archive.add(path, arcname=name, recursive=False)
    return stream.getvalue()


def contents(archive: bytes) -> Held:
    """What a backup holds: the mode and the bytes of every file."""
    held: Held = {}
    with tarfile.open(fileobj=io.BytesIO(archive), mode="r:gz") as tar:
        for entry in tar:
            source = tar.extractfile(entry) if entry.isfile() else None
            if source is None:
                raise ValueError(f"{entry.name} is not a file.")
            held[entry.name] = (entry.mode & 0o777, source.read())
    return held


def differences(held: Held, files: Mapping[str, Path]) -> list[str]:
    """What a backup and this computer do not agree on."""
    found = [f"{name} is not in the backup." for name in files.keys() - held.keys()]
    found += [f"{name} is only in the backup." for name in held.keys() - files.keys()]
    both = files.keys() & held.keys()
    found += [f"{name} has changed since the backup." for name in both if files[name].read_bytes() != held[name][1]]
    return sorted(found)


def put_back(held: Held, repo: Path, home: Path) -> tuple[list[Path], list[Path]]:
    """Writes the files that are missing. Returns them, and those that are there with other content: they stay."""
    places = {place(name, repo, home): entry for name, entry in held.items()}
    written, kept = [], []
    for path, (mode, content) in places.items():
        if path.exists():
            if path.read_bytes() != content:
                kept.append(path)
            continue
        path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
        with os.fdopen(os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL, mode), "wb") as file:
            file.write(content)
        written.append(path)
    return written, kept


def new_key() -> tuple[str, str]:
    """A new pair: the key that opens, and the half that only locks."""
    made = subprocess.run(["age-keygen"], check=True, capture_output=True, text=True).stdout
    key = next(line for line in made.splitlines() if line.startswith(KEY_START))
    half = subprocess.run(["age-keygen", "-y"], input=key, check=True, capture_output=True, text=True).stdout
    return key, half.strip()


def locked(data: bytes, recipient: Path) -> bytes:
    command = ["age", "--recipients-file", str(recipient)]
    return subprocess.run(command, input=data, check=True, capture_output=True).stdout


def opened(bundle: Path, key: str) -> bytes:
    command = ["age", "--decrypt", "--identity", "-", str(bundle)]
    return subprocess.run(command, input=key.encode(), check=True, capture_output=True).stdout


def to_clipboard(text: str) -> None:
    subprocess.run(["pbcopy"], input=text, check=True, text=True)


def from_clipboard() -> str:
    return subprocess.run(["pbpaste"], check=True, capture_output=True, text=True).stdout.strip()


def key_from(clipboard: str, ask: Callable[[str], str]) -> str:
    """The key of the backup: from the clipboard when it holds one, else typed without being shown."""
    if clipboard.startswith(KEY_START):
        return clipboard
    try:
        return ask("The key of the backup: ").strip()
    except EOFError:
        return ""


def opened_with_the_key(bundle: Path) -> Held | None:
    """What [bundle] holds, or nothing when there is no key that opens it. A key leaves the clipboard."""
    if not bundle.is_file():
        print(f"{bundle} is not there.", file=sys.stderr)
        return None
    clipboard = from_clipboard()
    key = key_from(clipboard, getpass.getpass)
    if not key.startswith(KEY_START):
        print("No key: copy the key of the backup in the password manager, or type it.", file=sys.stderr)
        return None
    try:
        return contents(opened(bundle, key))
    except subprocess.CalledProcessError:
        print(f"This key does not open {bundle}.", file=sys.stderr)
        return None
    finally:
        if clipboard.startswith(KEY_START):
            to_clipboard("")


def backup() -> int:
    files, missing = on_this_computer(REPO, HOME)
    if not files:
        print("None of the files is on this computer.", file=sys.stderr)
        return 1
    folder = HOME / KEYS
    folder.mkdir(mode=0o700, exist_ok=True)
    recipient = folder / RECIPIENT
    is_new = not recipient.exists()
    if is_new:
        key, half = new_key()
        to_clipboard(key)
        recipient.write_text(f"{half}\n")
    bundle = folder / BUNDLE
    bundle.write_bytes(locked(pack(files), recipient))
    bundle.chmod(0o600)
    print(f"{bundle} holds {len(files)} files:", *sorted(files), sep="\n  ")
    if missing:
        print("Not on this computer, so not in the backup:", *missing, sep="\n  ")
    print(f"sha256 {hashlib.sha256(bundle.read_bytes()).hexdigest()}")
    if is_new:
        print(
            "A new key opens it, and it is on the clipboard now and nowhere else:",
            "paste it into the password manager and write it on paper.",
            "Then copy it from there and run `make keys-check`.",
            sep="\n",
        )
    return 0


def check() -> int:
    bundle = HOME / KEYS / BUNDLE
    held = opened_with_the_key(bundle)
    if held is None:
        print(
            f"When the key is lost: delete {HOME / KEYS / RECIPIENT}, the next backup gets a new one.", file=sys.stderr
        )
        return 1
    if found := differences(held, on_this_computer(REPO, HOME)[0]):
        print(*found, "`make keys-backup` makes a new one.", sep="\n", file=sys.stderr)
        return 1
    print(f"The key opens {bundle}: {len(held)} files, each the same as on this computer.")
    return 0


def restore(source: Path) -> int:
    held = opened_with_the_key(source)
    if held is None:
        return 1
    written, kept = put_back(held, REPO, HOME)
    print(f"{len(written)} of {len(held)} files were missing and are back:", *written, sep="\n  ")
    if kept:
        print("These are there with other content and stay as they are:", *kept, sep="\n  ", file=sys.stderr)
    return 1 if kept else 0


def main(arguments: list[str]) -> int:
    if shutil.which("age") is None:
        print("age is missing (https://age-encryption.org): brew install age", file=sys.stderr)
        return 1
    try:
        match arguments:
            case ["backup"]:
                return backup()
            case ["check"]:
                return check()
            case ["restore", source]:
                return restore(Path(source).expanduser())
    except ValueError as error:
        print(error, file=sys.stderr)
        return 1
    print(__doc__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
