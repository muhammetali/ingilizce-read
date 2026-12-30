"""Usage: python tools/compare_snapshots.py BEFORE AFTER

Compares two outputs of infra/server/snapshot.sh and says what a step of ours did to the server. Our own containers,
images, volumes, networks and nginx files may come and go; the one port that is ours is named with --port and our sites
with --site. Everything else has to be as it was: any other difference is printed and ends with an error.
"""

import argparse
import re
import sys
from pathlib import Path

# How things look like that Litline brings to the server.
_OURS = {
    "container": re.compile(r"/litline-"),
    "image": re.compile(r"\S*/litline/|postgres:18-alpine "),
    "network": re.compile(r"litline_"),
    "volume": re.compile(r"litline_"),
    "nginx": re.compile(r"/etc/nginx/sites-(available|enabled)/litline\.\S+ "),
}
# These change by themselves all the time.
_ONLY_FOR_READING = {"now"}


def differences(before: str, after: str, *, port: int | None = None, sites: tuple[str, ...] = ()) -> list[str]:
    """The facts that are not ours and that only one of the two has: "- fact" was there, "+ fact" is new."""

    def foreign(snapshot: str) -> set[str]:
        return {
            line
            for line in snapshot.splitlines()
            if line.strip() and line.partition("\t")[0] not in _ONLY_FOR_READING and not _is_ours(line, port, sites)
        }

    was, is_now = foreign(before), foreign(after)
    changes = [(line, "-") for line in was - is_now] + [(line, "+") for line in is_now - was]
    return [f"{sign} {line}" for line, sign in sorted(changes)]


def _is_ours(line: str, port: int | None, sites: tuple[str, ...]) -> bool:
    kind, _, fact = line.partition("\t")
    if kind == "port":
        # Only on the server itself: a port that is open to the outside is never ours.
        return port is not None and fact == f"tcp 127.0.0.1:{port}"
    if kind == "site":
        return any(fact.startswith((f"http://{site} ", f"https://{site} ")) for site in sites)
    return kind in _OURS and bool(_OURS[kind].match(fact))


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("before", type=Path)
    parser.add_argument("after", type=Path)
    parser.add_argument("--port", type=int)
    parser.add_argument("--site", action="append", default=[])
    options = parser.parse_args()
    found = differences(
        options.before.read_text(), options.after.read_text(), port=options.port, sites=tuple(options.site)
    )
    print("\n".join(found) if found else "Nothing of the others has changed.")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
