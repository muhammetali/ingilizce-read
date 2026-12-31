"""Raises the version of the app and builds it for both shops: `make store-release [VERSION=1.1.0]`.

mobile/pubspec.yaml holds the version, the tags say what was done with it: `app-1.0.0+2` is the commit a build for the
shops was made of (tools/store_build.py), `v1.0.0` is set when that version is published. The number rises with every
build, the name once the shops have published the last one. A release that was interrupted before the first build goes
on where it stopped; when only one shop is left, `make store-build` makes its build from the same commit.
"""

import json
import re
import subprocess
import sys
import time
from collections.abc import Collection

import deploy_prod
import store_build
from store_build import PUBSPEC, VERSION, version_in


def _parts(name: str) -> tuple[int, ...]:
    return tuple(int(part) for part in name.split("."))


def next_version(now: str, tags: Collection[str], wanted: str | None = None) -> str:
    """The version of the next build, [wanted] is a name for more than a small step."""
    name, number = now.split("+")
    built = max((int(tag.rpartition("+")[2]) for tag in tags if tag.startswith("app-")), default=0)
    published = max((_parts(tag[1:]) for tag in tags if re.fullmatch(r"v\d+\.\d+\.\d+", tag)), default=(0, 0, 0))
    if wanted is not None:
        if not re.fullmatch(r"\d+\.\d+\.\d+", wanted) or _parts(wanted) < _parts(name) or _parts(wanted) <= published:
            raise ValueError(f"{wanted} does not follow {name}.")
        name = wanted
    elif _parts(name) <= published:
        name = ".".join(str(part) for part in (*published[:2], published[2] + 1))
    return f"{name}+{number if int(number) > built else built + 1}"


def with_version(pubspec: str, version: str) -> str:
    return VERSION.sub(f"version: {version}", pubspec, count=1)


def wait_for_checks(commit: str) -> bool:
    """The checks on GitHub begin some seconds after the push."""
    query = ("--workflow", "ci.yml", "--commit", commit, "--json", "databaseId")
    for _ in range(24):
        if runs := json.loads(deploy_prod.output_of("gh", "run", "list", *query)):
            watch = ["gh", "run", "watch", str(runs[0]["databaseId"]), "--exit-status", "--interval", "20"]
            return subprocess.run(watch, stdout=subprocess.DEVNULL, check=False).returncode == 0
        time.sleep(5)
    return False


def main(arguments: list[str]) -> int:
    if len(arguments) > 1:
        print(__doc__, file=sys.stderr)
        return 2
    git = ("git", "-C", str(PUBSPEC.parent))
    if deploy_prod.output_of(*git, "status", "--porcelain"):
        print("The folder holds changes that are not in the commit.", file=sys.stderr)
        return 1
    pubspec = PUBSPEC.read_text()
    try:
        version = next_version(version_in(pubspec), store_build.tags(), *arguments)
    except ValueError as error:
        print(error, file=sys.stderr)
        return 1
    if version != version_in(pubspec):
        # Nothing goes to main by itself.
        if deploy_prod.output_of(*git, "branch", "--show-current") in ("", "main"):
            subprocess.run([*git, "switch", "--create", f"release/{version}"], check=True)
        PUBSPEC.write_text(with_version(pubspec, version))
        subprocess.run([*git, "commit", "--message", f"Release {version}", "--", PUBSPEC], check=True)
    subprocess.run([*git, "push", "--set-upstream", "origin", "HEAD"], check=True)
    print(f"{version} waits for the checks on GitHub.", flush=True)
    if not wait_for_checks(deploy_prod.output_of(*git, "rev-parse", "HEAD")):
        print("The checks on GitHub have not passed for this commit.", file=sys.stderr)
        return 1
    return max(store_build.main([platform]) for platform in store_build.BUILDS)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
