"""Measure frame times on a phone with a long story, then put the normal app back.

Runs on the Mac, not in Docker, because it needs the phone:

    python3 tools/measure_frames.py android <adb serial>
    python3 tools/measure_frames.py iphone <udid>

The measuring app starts paused and waits for this computer. Whatever goes wrong,
every step has a time limit and the normal app is installed again at the end, so a
phone is never left on the launch screen. An iPhone that has locked itself during
the build is waited for; while it measures, the app keeps the screen on.
"""

import contextlib
import json
import os
import shutil
import signal
import subprocess
import sys
import tempfile
import time
from pathlib import Path

APP_DIR = Path(__file__).parent.parent / "mobile"
RESULT = APP_DIR / "build/integration_response_data.json"
APP = "com.fixmob.litline"
NORMAL_APP = "--dart-define-from-file=env/dev.json"
TARGET = "integration_test/frames_test.dart"
DRIVER = "test_driver/frames_driver.dart"
IPHONE_BUILD = "build/ios/iphoneos/Runner.app"
LOCAL_PORT = 45555
BUILD_LIMIT_S = 900
RUN_LIMIT_S = 240
UNLOCK_LIMIT_S = 300
UNLOCK_EVERY_S = 3
TCP_LISTEN = "0A"


def run(*command: str, limit: int = 60, env: dict | None = None) -> str:
    """Run a command with a time limit; on a timeout its children are stopped too."""
    process = subprocess.Popen(
        command,
        cwd=APP_DIR,
        env={**os.environ, **(env or {})},
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        start_new_session=True,
    )
    try:
        output, _ = process.communicate(timeout=limit)
    except BaseException:
        with contextlib.suppress(ProcessLookupError):
            os.killpg(process.pid, signal.SIGKILL)
        process.wait()
        raise
    if process.returncode != 0:
        # The Apple team id is printed by the build; it must not end up in a report.
        lines = [line for line in output.splitlines() if "development team" not in line.lower()]
        raise RuntimeError(f"{' '.join(command[:4])} failed:\n" + "\n".join(lines[-15:]))
    return output


def listening_port(tables: str, uid: str) -> int | None:
    """The port the app of `uid` listens on, from the text of /proc/net/tcp and tcp6."""
    for line in tables.splitlines():
        fields = line.split()
        if len(fields) > 7 and fields[3] == TCP_LISTEN and fields[7] == uid:
            return int(fields[1].rpartition(":")[2], 16)
    return None


def percentile(values: list[int], share: float) -> int:
    ordered = sorted(values)
    return ordered[min(len(ordered) - 1, int(share * len(ordered)))]


def summary(data: dict) -> list[str]:
    """One line per part and thread, in milliseconds, against the screen's own frame time."""
    budget = 1_000_000 / data["refresh_rate"]
    screen = f"screen {data['refresh_rate']:.0f} Hz, {budget / 1000:.1f} ms per frame"
    lines = [f"{screen}; story ready in {data['open_ms']} ms"]
    for part in ("reading", "jumping", "scrolling"):
        for name, key in (("build", "frame_build_times"), ("raster", "frame_rasterizer_times")):
            times = data[part][key]
            lines.append(
                f"{part:9} {name:6} frames {len(times):5}  average {sum(times) / len(times) / 1000:5.2f}"
                f"  p90 {percentile(times, 0.9) / 1000:5.2f}  p99 {percentile(times, 0.99) / 1000:5.2f}"
                f"  worst {max(times) / 1000:5.1f}  over budget {sum(time > budget for time in times)}"
            )
    return lines


class Android:
    def __init__(self, device: str) -> None:
        self._adb = (
            os.environ.get("ADB") or shutil.which("adb") or str(Path.home() / "Library/Android/sdk/platform-tools/adb"),
            "-s",
            device,
        )

    def _shell(self, command: str) -> str:
        return run(*self._adb, "shell", command, limit=20).replace("\r", "")

    def build(self, keep: Path) -> None:
        run("fvm", "flutter", "build", "apk", "--release", NORMAL_APP, limit=BUILD_LIMIT_S)
        shutil.copy(APP_DIR / "build/app/outputs/flutter-apk/app-release.apk", keep / "normal.apk")
        run("fvm", "flutter", "build", "apk", "--profile", f"--target={TARGET}", limit=BUILD_LIMIT_S)

    def measure(self) -> None:
        """Connect to the app directly: `flutter drive` needs logcat, which some phones keep off."""
        run(*self._adb, "install", "-r", "build/app/outputs/flutter-apk/app-profile.apk", limit=180)
        self._shell(f"am force-stop {APP}; input keyevent KEYCODE_WAKEUP")
        self._shell(f"am start -n {APP}/.MainActivity --ez start-paused true --ez disable-service-auth-codes true")
        port = self._wait_for_port()
        run(*self._adb, "forward", f"tcp:{LOCAL_PORT}", f"tcp:{port}")
        try:
            run(
                "fvm",
                "dart",
                "run",
                DRIVER,
                limit=RUN_LIMIT_S,
                env={"VM_SERVICE_URL": f"http://127.0.0.1:{LOCAL_PORT}/"},
            )
        finally:
            run(*self._adb, "forward", "--remove", f"tcp:{LOCAL_PORT}")

    def _wait_for_port(self) -> int:
        for _ in range(20):
            time.sleep(1)
            uid = self._shell(f"stat -c %u /proc/$(pidof {APP}) 2>/dev/null || true").strip()
            port = listening_port(self._shell("cat /proc/net/tcp /proc/net/tcp6"), uid) if uid else None
            if port:
                return port
        raise RuntimeError("the measuring app did not open its connection")

    def restore(self, keep: Path) -> None:
        run(*self._adb, "install", "-r", str(keep / "normal.apk"), limit=180)
        self._shell(f"am start -n {APP}/.MainActivity")


class IPhone:
    def __init__(self, device: str) -> None:
        self._device = device

    def build(self, keep: Path) -> None:
        run("fvm", "flutter", "build", "ios", "--release", NORMAL_APP, limit=BUILD_LIMIT_S)
        shutil.copytree(APP_DIR / IPHONE_BUILD, keep / "Runner.app", symlinks=True)
        run("fvm", "flutter", "build", "ios", "--profile", f"--target={TARGET}", limit=BUILD_LIMIT_S)

    def _wait_until_unlocked(self) -> None:
        """No app can be opened on a locked iPhone: the measuring would only run into its time limit."""
        for attempt in range(UNLOCK_LIMIT_S // UNLOCK_EVERY_S):
            state = run("xcrun", "devicectl", "device", "info", "lockState", "--device", self._device)
            if "passcodeRequired: false" in state:
                return
            if attempt == 0:
                print("the iPhone is locked: unlock it", flush=True)
            time.sleep(UNLOCK_EVERY_S)
        raise RuntimeError("the iPhone stayed locked; unlock it and start again")

    def measure(self) -> None:
        self._wait_until_unlocked()
        run(
            "fvm",
            "flutter",
            "drive",
            "--profile",
            # As it was built just now: another build would give the phone time to lock itself.
            f"--use-application-binary={IPHONE_BUILD}",
            "--no-dds",
            # Otherwise the app is removed at the end, together with the progress of the reader.
            "--keep-app-running",
            f"--driver={DRIVER}",
            f"--target={TARGET}",
            "-d",
            self._device,
            limit=RUN_LIMIT_S + 120,
        )

    def restore(self, keep: Path) -> None:
        app = str(keep / "Runner.app")
        run("xcrun", "devicectl", "device", "install", "app", "--device", self._device, app, limit=180)
        run("xcrun", "devicectl", "device", "process", "launch", "--device", self._device, "--terminate-existing", APP)


def main() -> None:
    phones = {"android": Android, "iphone": IPhone}
    if len(sys.argv) != 3 or sys.argv[1] not in phones:
        sys.exit(__doc__)
    phone = phones[sys.argv[1]](sys.argv[2])
    with tempfile.TemporaryDirectory() as folder:
        keep = Path(folder)
        print("building", flush=True)
        phone.build(keep)
        RESULT.unlink(missing_ok=True)
        print("measuring; do not touch the phone", flush=True)
        try:
            phone.measure()
        finally:
            phone.restore(keep)
            print("the normal app is back on the phone", flush=True)
    print("\n".join(summary(json.loads(RESULT.read_text()))))


if __name__ == "__main__":
    main()
