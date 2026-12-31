"""Usage: git ls-files -z --cached --others --exclude-standard | python tools/ssot_check.py

Finds facts written in a second place: fixed colours, texts and language codes, settings only one side knows, code
that goes around an interface, and anything that looks like a secret. `make ssot-check` runs it.

A false alarm gets a comment on its line that says why: "ssot-ok: <reason>". The check itself stays on.
"""

import ipaddress
import json
import re
import sys
from collections.abc import Callable, Iterable, Iterator
from dataclasses import dataclass
from functools import cache
from pathlib import Path

EXCEPTION = re.compile(r"ssot-ok: \S+")

ENV_EXAMPLE = ".env.example"
SERVER_ENV_EXAMPLE = "infra/server/.env.example"
CONFIG_DEFAULTS = "backend/apps/remote_config/defaults.json"
CONTRACT = "contracts/openapi.json"

# The only places that may import the library of a provider.
PROVIDER_CODE = ("backend/apps/pipeline/providers/", "backend/apps/publishing/storage.py")
# What package managers write: names of versions, which look like keys.
LOCK_FILES = (".lock", "/Package.resolved")
# Made from the design system by tools/site_brand.py.
SITE_BRAND = "site/brand/"
ADS_CODE = "mobile/lib/features/ads/"
# The only features that know of ads at all.
AD_PLACES = (ADS_CODE, "mobile/lib/features/library/", "mobile/lib/features/settings/")

_LITERAL = r"""(?P<quote>['"])(?P<text>(?:\\.|(?!(?P=quote)).)*)(?P=quote)"""
_WIDGET_TEXT = re.compile(r"\b(?:Text|SelectableText|TextSpan)\(\s*" + _LITERAL)
_NAMED_TEXT = re.compile(
    r"\b(?:text|label|title|message|tooltip|hintText|labelText|helperText|errorText|semanticLabel|semanticsLabel)"
    r":\s*" + _LITERAL
)
_INTERPOLATION = re.compile(r"\$\{[^}]*\}|\$\w+")

# Hashes that are public by nature: checksums, Flutter's own revision, the pinned version of a CI action.
_PUBLIC_HASH = re.compile(
    r"sha256|\brevision: |_revision: |\buses: [\w./-]+@[0-9a-f]{40}\b|\b[0-9a-f]{64}  \S", re.IGNORECASE
)
# What our own names contain: the id of a story and the hash at the end of a published file.
_OWN_NAME = re.compile(r"\b[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}\b|-[0-9a-f]{16}(?=\.\w)")
_LONG_WORD = re.compile(r"[A-Za-z0-9+_-]{32,}")
_ADDRESS = re.compile(r"(?<![\w.])\d{1,3}(?:\.\d{1,3}){3}(?![\w.])")
_SECRET_NAME = re.compile(r"KEY|PASSWORD|SECRET|TOKEN")
_KNOWN_SECRETS = {
    "an API key": re.compile(r"\bsk-[A-Za-z0-9_-]{16,}|\bAIza[A-Za-z0-9_-]{20,}|\bAKIA[A-Z0-9]{12,}"),
    "a token": re.compile(
        r"\bgh[pousr]_[A-Za-z0-9]{20,}|\bgithub_pat_\w{20,}|\bxox[abpr]-[\w-]{10,}|\beyJ[\w-]{10,}\.eyJ"
    ),
    "a private key": re.compile(r"-----BEGIN [A-Z ]*PRIVATE KEY-----"),
    # Google's own account for trying ads out is public.
    "an ad network id": re.compile(r"\bca-app-pub-(?!3940256099942544\b)\d+"),
    "an Apple team": re.compile(r"\bDEVELOPMENT_TEAM\s*=\s*\"?[A-Z0-9]{10}\b"),
    "a folder of someone's computer": re.compile(r"/Users/\w+|/home/(?!app\b)\w+"),
}


@dataclass(frozen=True, order=True)
class Problem:
    path: str
    line: int
    message: str

    def __str__(self) -> str:
        return f"{self.path}:{self.line}: {self.message}"


class Repository:
    def __init__(self, root: Path, paths: Iterable[str]):
        self.root = root
        # A deleted file is still listed until its removal is staged.
        self.paths = sorted(path for path in set(paths) if (root / path).is_file())

    @cache  # noqa: B019  (one repository lives as long as the program)
    def text(self, path: str) -> str:
        data = (self.root / path).read_bytes()
        return "" if b"\0" in data else data.decode("utf-8", errors="replace")

    def lines(self, path: str) -> Iterator[tuple[int, str]]:
        yield from enumerate(self.text(path).splitlines(), start=1)

    def code(self, *folders: str, suffix: str) -> list[str]:
        """Source files written by hand, without tests and without what a generator wrote."""
        return [
            path
            for path in self.paths
            if path.startswith(folders)
            and path.endswith(suffix)
            and not re.search(r"/(tests?|migrations|generated)/|\.g\.dart$", path)
        ]

    def excused(self, problem: Problem) -> bool:
        lines = self.text(problem.path).splitlines()
        return 0 < problem.line <= len(lines) and bool(EXCEPTION.search(lines[problem.line - 1]))


def search(repository: Repository, paths: Iterable[str], pattern: str, message: str) -> Iterator[Problem]:
    """Every line of code with the pattern; lines that are only a comment do not count."""
    expression = re.compile(pattern)
    for path in paths:
        for number, line in repository.lines(path):
            if not line.lstrip().startswith(("#", "//")) and expression.search(line):
                yield Problem(path, number, message)


def app_code(repository: Repository) -> list[str]:
    return repository.code("mobile/lib/", "packages/reader/lib/", suffix=".dart")


def environment_names(repository: Repository) -> Iterator[Problem]:
    """.env.example lists exactly the variables that the settings and Docker Compose read.

    A variable that an image sets for itself is not listed: a line in .env would take the place of the right value.
    """
    if ENV_EXAMPLE not in repository.paths:
        return
    listed = {
        match[1]: number
        for number, line in repository.lines(ENV_EXAMPLE)
        if (match := re.match(r"([A-Z][A-Z0-9_]*)=", line))
    }
    read: dict[str, tuple[str, int]] = {}
    settings = repository.code("backend/config/", suffix=".py")
    sources = [(path, r"\benv\.\w+\(\s*\"([A-Z][A-Z0-9_]*)\"") for path in settings]
    sources += [(path, r"\$\{([A-Z][A-Z0-9_]*)") for path in repository.paths if path == "docker-compose.yml"]
    for path, pattern in sources:
        for match in re.finditer(pattern, repository.text(path)):
            read.setdefault(match[1], (path, line_of(repository.text(path), match.start())))
    images = [path for path in repository.paths if path.startswith("infra/docker/")]
    from_image = {
        name for path in images for name in re.findall(r"^ENV ([A-Z][A-Z0-9_]*)=", repository.text(path), re.M)
    }
    for name in read.keys() - listed.keys() - from_image:
        yield Problem(*read[name], f"{name} is not in {ENV_EXAMPLE}")
    for name in listed.keys() & from_image:
        yield Problem(ENV_EXAMPLE, listed[name], f"{name} is set by an image and must not be in {ENV_EXAMPLE}")
    # Django itself reads this one.
    for name in listed.keys() - read.keys() - {"DJANGO_SETTINGS_MODULE"}:
        yield Problem(ENV_EXAMPLE, listed[name], f"nothing reads {name}")


def server_environment_names(repository: Repository) -> Iterator[Problem]:
    """The .env.example of the live server lists exactly what its Compose file and its release script read."""
    if SERVER_ENV_EXAMPLE not in repository.paths:
        return
    lines = repository.lines(SERVER_ENV_EXAMPLE)
    listed = {match[1]: number for number, line in lines if (match := re.match(r"([A-Z][A-Z0-9_]*)=", line))}
    read: dict[str, tuple[str, int]] = {}
    for path, pattern in (
        ("docker-compose.prod.yml", r"\$\{([A-Z][A-Z0-9_]*)"),
        ("infra/server/nginx.conf", r"@([A-Z][A-Z0-9_]*)@"),
        ("infra/server/release.sh", r"\bvalue ([A-Z][A-Z0-9_]*)"),
    ):
        source = repository.text(path) if path in repository.paths else ""
        for match in re.finditer(pattern, source):
            read.setdefault(match[1], (path, line_of(source, match.start())))
    # The release script knows it: the name of the folder it is in.
    for name in read.keys() - listed.keys() - {"APP_VERSION"}:
        yield Problem(*read[name], f"{name} is not in {SERVER_ENV_EXAMPLE}")
    for name in listed.keys() - read.keys():
        yield Problem(SERVER_ENV_EXAMPLE, listed[name], f"nothing reads {name}")


def environment_access(repository: Repository) -> Iterator[Problem]:
    paths = [path for path in repository.code("backend/", suffix=".py") if not path.startswith("backend/config/")]
    message = "environment variables are read in backend/config only; use django.conf.settings"
    yield from search(
        repository, paths, r"\bos\.environ\b|\bgetenv\b|import environ\b|^\s*from config import env\b", message
    )


def fixed_colors(repository: Repository) -> Iterator[Problem]:
    pattern = r"\bColor\(0x|\bColor\.from|(?<!\w)(?:Cupertino)?Colors\."
    yield from search(repository, app_code(repository), pattern, "a fixed colour; use AppColors")


def fixed_site_colors(repository: Repository) -> Iterator[Problem]:
    paths = [
        path
        for path in repository.paths
        if path.startswith("site/") and not path.startswith(SITE_BRAND) and path.endswith((".css", ".html"))
    ]
    pattern = r"#[0-9a-fA-F]{3,8}\b|\b(?:rgb|hsl|oklch)a?\("
    yield from search(repository, paths, pattern, f"a fixed colour; {SITE_BRAND}colors.css has those of the app")


def fixed_styles(repository: Repository) -> Iterator[Problem]:
    pattern = r"\bTextStyle\(|\bfontSize:|\bfontFamily:"
    yield from search(repository, app_code(repository), pattern, "a fixed text style; use AppText")


def fixed_texts(repository: Repository) -> Iterator[Problem]:
    """Words for the user written in the code. A literal of values and signs only ('$count / $total') is fine."""
    for path in repository.code("mobile/lib/", "packages/", suffix=".dart"):
        if not re.match(r"mobile/lib/|packages/\w+/lib/", path):
            continue
        source = repository.text(path)
        for pattern in (_WIDGET_TEXT, _NAMED_TEXT):
            for match in pattern.finditer(source):
                if any(letter.isalpha() for letter in _INTERPOLATION.sub("", match["text"])):
                    yield Problem(path, line_of(source, match.start("text")), "a fixed text; put it in app_tr.arb")


def fixed_languages(repository: Repository) -> Iterator[Problem]:
    paths = repository.code("backend/", suffix=".py") + [
        path for path in repository.code("mobile/lib/", "packages/", suffix=".dart") if "/lib/" in path
    ]
    pattern = r"""['"](?:en|tr)(?:[-_][A-Za-z]{2})?['"]"""
    yield from search(repository, paths, pattern, "a fixed language code; it comes from the course")


def provider_imports(repository: Repository) -> Iterator[Problem]:
    backend = [path for path in repository.code("backend/", suffix=".py") if not path.startswith(PROVIDER_CODE)]
    pattern = r"^\s*(?:from|import)\s+(?:anthropic|azure|boto3|botocore|kokoro_onnx|onnxruntime)\b"
    yield from search(repository, backend, pattern, "the library of a provider; only its own class imports it")
    app = [path for path in app_code(repository) if not path.startswith(ADS_CODE)]
    yield from search(repository, app, r"package:google_mobile_ads/", f"the ad network; only {ADS_CODE} imports it")


def ad_gate_imports(repository: Repository) -> Iterator[Problem]:
    """Nobody is shown an ad while reading, listening, answering or reviewing."""
    paths = [path for path in repository.code("mobile/lib/features/", suffix=".dart") if not path.startswith(AD_PLACES)]
    paths += repository.code("packages/", suffix=".dart")
    pattern = r"package:litline/core/ads/|\badGateProvider\b"
    yield from search(repository, paths, pattern, "an ad where there are none; only the library and the settings may")


def feature_imports(repository: Repository) -> Iterator[Problem]:
    for path in repository.code("mobile/lib/features/", suffix=".dart"):
        own = path.split("/")[3]
        pattern = rf"^\s*(?:import|export)\s+['\"]package:litline/features/(?!{re.escape(own)}/)"
        yield from search(repository, [path], pattern, "another feature; what both need belongs in core/")


def remote_config_keys(repository: Repository) -> Iterator[Problem]:
    """The app's class is made from the contract, so the contract stands for the app here."""
    if CONFIG_DEFAULTS not in repository.paths or CONTRACT not in repository.paths:
        return
    backend = {entry["key"] for entry in json.loads(repository.text(CONFIG_DEFAULTS))}
    app = set(json.loads(repository.text(CONTRACT))["components"]["schemas"]["RemoteConfig"]["properties"])
    for key in backend - app:
        yield Problem(CONFIG_DEFAULTS, 1, f"{key} is not in {CONTRACT}")
    for key in app - backend:
        yield Problem(CONTRACT, 1, f"{key} has no first value in {CONFIG_DEFAULTS}")


def secrets(repository: Repository) -> Iterator[Problem]:
    """Never shows what it found."""
    for path in repository.paths:
        if path.endswith(LOCK_FILES):
            continue
        for number, line in repository.lines(path):
            for name, pattern in _KNOWN_SECRETS.items():
                if pattern.search(line):
                    yield Problem(path, number, f"looks like {name}")
            if not _PUBLIC_HASH.search(line) and any(map(is_random, _LONG_WORD.findall(_OWN_NAME.sub("", line)))):
                yield Problem(path, number, "a long random word; is it a key?")
            if any(map(is_public_address, _ADDRESS.findall(line))):
                yield Problem(path, number, "the address of a server")
    for path in {ENV_EXAMPLE, SERVER_ENV_EXAMPLE}.intersection(repository.paths):
        for number, line in repository.lines(path):
            name, _, value = line.partition("=")
            # Where a key lies is no secret.
            if name.endswith("_FILE") or not re.fullmatch(r"[A-Z][A-Z0-9_]*", name):
                continue
            if _SECRET_NAME.search(name) and value not in {"", "change-me"}:
                yield Problem(path, number, f"{name} must stay empty or change-me")


def is_random(word: str) -> bool:
    """Names have their digits in one or two places, keys all over."""
    return len(re.findall(r"\d+", word)) >= 3 and bool(re.search(r"[A-Za-z]", word))


def is_public_address(text: str) -> bool:
    try:
        return ipaddress.ip_address(text).is_global
    except ValueError:
        return False


def line_of(source: str, position: int) -> int:
    return source.count("\n", 0, position) + 1


CHECKS: tuple[Callable[[Repository], Iterator[Problem]], ...] = (
    environment_names,
    server_environment_names,
    environment_access,
    fixed_colors,
    fixed_site_colors,
    fixed_styles,
    fixed_texts,
    fixed_languages,
    provider_imports,
    ad_gate_imports,
    feature_imports,
    remote_config_keys,
    secrets,
)


def problems(repository: Repository) -> list[Problem]:
    found = {problem for check in CHECKS for problem in check(repository)}
    return sorted(problem for problem in found if not repository.excused(problem))


def main() -> int:
    repository = Repository(Path.cwd(), filter(None, sys.stdin.read().split("\0")))
    if not repository.paths:
        print("No files given; see the first lines of tools/ssot_check.py.", file=sys.stderr)
        return 2
    found = problems(repository)
    for problem in found:
        print(problem)
    print(f"{len(repository.paths)} files, {len(found)} problems")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
