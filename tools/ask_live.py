"""Asks the live site how it is: API_BASE_URL=... CONTENT_BASE_URL=... python tools/ask_live.py site|backup

`site` asks what a phone asks, `backup` whether there was a backup last night. watch.yml and backup.yml in
.github/workflows run this; when it fails, GitHub writes an e-mail.
"""

import os
import sys
import time
import urllib.request
from collections.abc import Callable
from datetime import UTC, datetime, timedelta
from http.client import HTTPException

# A change of version or the way back to a backup takes the site away for less than this.
PATIENCE = 120
PAUSE = 10
# By the time anybody asks, the backup of the night before is older than this, and the one of last night is not.
BACKUP_AGE = timedelta(hours=24)


def answer(url: str) -> str:
    # Cloudflare turns the name away that Python gives itself.
    request = urllib.request.Request(url, headers={"User-Agent": "litline-watch"})  # noqa: S310  (our own addresses)
    with urllib.request.urlopen(request, timeout=15) as response:  # noqa: S310
        return response.read().decode()


def problem(url: str) -> str | None:
    """Why this address gives no good answer; None when it does."""
    try:
        answer(url)
    except (OSError, HTTPException) as error:  # no connection, no certificate, too late, half an answer, or a 503
        return repr(error)
    return None


def problem_of_backup(url: str) -> str | None:
    """Why the time that stands at this address is not that of last night; None when it is."""
    try:
        made = datetime.fromisoformat(answer(url).strip())
    except (OSError, HTTPException, ValueError) as error:
        return repr(error)
    return None if datetime.now(UTC) - made < BACKUP_AGE else f"the newest one was made at {made}"


def stays_away(
    url: str,
    problem: Callable[[str], str | None],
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
    api, content = os.environ["API_BASE_URL"], os.environ["CONTENT_BASE_URL"]
    questions = {
        "site": [
            ("The API and its database", api + "/v1/health", problem),
            ("The published stories", content + "/v1/courses.json", problem),
        ],
        "backup": [("The backup of last night", api + "/status/backup", problem_of_backup)],
    }
    found = [(what, stays_away(url, problem)) for what, url, problem in questions[sys.argv[1]]]
    for what, trouble in found:
        print(f"{what}: {trouble or 'fine'}")
    return int(any(trouble for _, trouble in found))


if __name__ == "__main__":
    sys.exit(main())
