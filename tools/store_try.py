"""Starts the app of the shops on an Android phone: `make store-try DEVICE=<id>`.

It is built as for Google Play, with the live values and made small by R8, but with the debug key: so it goes over the
development build and what was read stays. No other build shows what R8 took out too much. For an iPhone there is
TestFlight.
"""

import os
import subprocess
import sys
import time
from pathlib import Path

MOBILE = Path(__file__).resolve().parents[1] / "mobile"
APP = "com.fixmob.litline"
ADB = Path(os.environ.get("ANDROID_HOME", Path.home() / "Library/Android/sdk")) / "platform-tools/adb"
BUILD = ["fvm", "flutter", "build", "apk", "--release", "--target-platform=android-arm64"]
RESULT = "build/app/outputs/flutter-apk/app-release.apk"


def trouble(processes: list[str], crashes: str) -> str | None:
    """What went wrong; the processes are those of the app right after the start and some seconds later."""
    if all(processes) and len(set(processes)) == 1:
        return None
    # A line of the log: day, time, process, thread, level, tag and text.
    lines = [line.split(maxsplit=5) for line in crashes.splitlines()]
    ours = {line[2] for line in lines if len(line) == 6 and f"Process: {APP}," in line[5]}
    last_words = [line[5] for line in lines if len(line) == 6 and line[2] in ours]
    return "\n".join(["The app did not stay open.", *last_words])


def main(arguments: list[str]) -> int:
    if len(arguments) != 1:
        print(__doc__, file=sys.stderr)
        return 2

    def on_phone(*command: str) -> str:
        done = subprocess.run([ADB, "-s", arguments[0], *command], capture_output=True, text=True, timeout=120)
        return done.stdout.strip()

    subprocess.run(["make", "seed", "ENV=prod"], cwd=MOBILE.parent, check=True)
    subprocess.run([*BUILD, "--dart-define-from-file=env/prod.json"], cwd=MOBILE, check=True)
    subprocess.run([ADB, "-s", arguments[0], "install", "-r", MOBILE / RESULT], check=True)
    since = on_phone("shell", "date", "+'%m-%d %H:%M:%S.000'")
    on_phone("shell", "am", "start", "-n", f"{APP}/.MainActivity")
    processes = []
    for seconds in (2, 10):
        time.sleep(seconds)
        processes.append(on_phone("shell", "pidof", APP))
    if found := trouble(processes, on_phone("logcat", "-b", "crash", "-d", "-t", since)):
        print(found, file=sys.stderr)
        return 1
    print("The app of the shops starts and stays open.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
