"""Asks the live site what a phone asks it: API_BASE_URL=... CONTENT_BASE_URL=... python tools/ask_live.py

.github/workflows/watch.yml runs this all day long; when it fails, GitHub writes an e-mail.
"""

import os
import sys
import time
import urllib.request
from collections.abc import Callable
from http.client import HTTPException

# A change of version or the way back to a backup takes the site away for less than this.
PATIENCE = 120
PAUSE = 10


def problem(url: str) -> str | None:
    """Why this address gives no good answer; None when it does."""
    # Cloudflare turns the name away that Python gives itself.
    request = urllib.request.Request(url, headers={"User-Agent": "litline-watch"})  # noqa: S310  (our own addresses)
    try:
        with urllib.request.urlopen(request, timeout=15) as answer:  # noqa: S310
            answer.read()
    except (OSError, HTTPException) as error:  # no connection, no certificate, too late, half an answer, or a 503
        return repr(error)
    return None


def stays_away(
    url: str,
    problem: Callable[[str], str | None] = problem,
    clock: Callable[[], float] = time.monotonic,
    sleep: Callable[[float], None] = time.sleep,
) -> str | None:
    """The last problem of an address that gave no good answer for as long as our patience lasts."""
    end = clock() + PATIENCE
    while found := problem(url):
        if clock() >= end:
            return found
        sleep(PAUSE)
    return None


def main() -> int:
    questions = {
        "The API and its database": os.environ["API_BASE_URL"] + "/v1/health",
        "The published stories": os.environ["CONTENT_BASE_URL"] + "/v1/courses.json",
    }
    down = False
    for what, url in questions.items():
        found = stays_away(url)
        down = down or found is not None
        print(f"{what}: {found or 'fine'}")
    return int(down)


if __name__ == "__main__":
    sys.exit(main())
