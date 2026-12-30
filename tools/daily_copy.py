"""Usage: make daily-copy SERVER=<name in ~/.ssh/config>

Fetches the newest backup of the live server to this Mac once a day. launchd runs `make fetch-backup` at ten, or as soon
as the computer is awake again, and after every login. When that does not work, a notification says so.
`make daily-copy-off` ends it; the copies stay.
"""

import os
import plistlib
import subprocess
import sys
from pathlib import Path

NAME = "com.fixmob.litline.backup"
REPOSITORY = Path(__file__).resolve().parent.parent
AGENT = Path.home() / "Library/LaunchAgents" / f"{NAME}.plist"
LOG = Path.home() / "Library/Logs/litline-backup.log"

# Without the internet right after waking up, a later try often works.
SCRIPT = """
for pause in 0 60 300; do
  sleep "$pause"
  make fetch-backup && exit
done
osascript -e 'display notification "The backup of the live server was not copied." with title "Litline"'
exit 1
"""


def agent(server: str) -> dict[str, object]:
    return {
        "Label": NAME,
        "ProgramArguments": ["/bin/sh", "-c", SCRIPT],
        "WorkingDirectory": str(REPOSITORY),
        "EnvironmentVariables": {"SERVER": server},
        "StartCalendarInterval": {"Hour": 10, "Minute": 0},
        "RunAtLoad": True,
        "ProcessType": "Background",
        "StandardOutPath": str(LOG),
        "StandardErrorPath": str(LOG),
    }


def launchctl(*command: str) -> int:
    return subprocess.run(["launchctl", *command], check=False).returncode


def main() -> int:
    domain = f"gui/{os.getuid()}"
    server = os.environ.get("SERVER")
    off = sys.argv[1:] == ["off"]
    if not off and not server:
        print("SERVER is missing: the name of the server in ~/.ssh/config", file=sys.stderr)
        return 1
    if AGENT.exists():
        launchctl("bootout", f"{domain}/{NAME}")
        AGENT.unlink()
    if off:
        return 0
    AGENT.write_bytes(plistlib.dumps(agent(server)))
    return launchctl("bootstrap", domain, str(AGENT))


if __name__ == "__main__":
    sys.exit(main())
