import plistlib
import subprocess
from pathlib import Path

import pytest

import daily_copy


@pytest.fixture
def commands(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> list[tuple[str, ...]]:
    """What launchd was told; the agent goes into a folder of the test."""
    told: list[tuple[str, ...]] = []
    monkeypatch.setattr(daily_copy, "AGENT", tmp_path / "agent.plist")
    monkeypatch.setattr(daily_copy, "launchctl", lambda *command: told.append(command) or 0)
    monkeypatch.setattr("os.getuid", lambda: 501)
    monkeypatch.setattr("sys.argv", ["daily_copy.py"])
    monkeypatch.setenv("SERVER", "example")
    return told


def test_the_computer_fetches_a_copy_every_day(commands: list[tuple[str, ...]]) -> None:
    assert daily_copy.main() == 0
    assert commands == [("bootstrap", "gui/501", str(daily_copy.AGENT))]
    agent = plistlib.loads(daily_copy.AGENT.read_bytes())
    assert agent["EnvironmentVariables"] == {"SERVER": "example"}
    assert agent["StartCalendarInterval"] == {"Hour": 10, "Minute": 0}
    assert (Path(agent["WorkingDirectory"]) / "Makefile").exists()


def test_a_second_time_replaces_the_first(commands: list[tuple[str, ...]]) -> None:
    daily_copy.main()
    commands.clear()
    assert daily_copy.main() == 0
    assert [command[0] for command in commands] == ["bootout", "bootstrap"]


def test_it_can_be_ended(commands: list[tuple[str, ...]], monkeypatch: pytest.MonkeyPatch) -> None:
    daily_copy.main()
    commands.clear()
    monkeypatch.setattr("sys.argv", ["daily_copy.py", "off"])
    monkeypatch.delenv("SERVER")
    assert daily_copy.main() == 0
    assert commands == [("bootout", "gui/501/com.fixmob.litline.backup")]
    assert not daily_copy.AGENT.exists()


def test_without_a_server_everything_stays(commands: list[tuple[str, ...]], monkeypatch: pytest.MonkeyPatch) -> None:
    daily_copy.main()
    commands.clear()
    monkeypatch.delenv("SERVER")
    assert daily_copy.main() == 1
    assert commands == []
    assert daily_copy.AGENT.exists()


@pytest.mark.parametrize(
    ("failures", "status", "calls"),
    [
        (0, 0, ["sleep 0", "make"]),
        (1, 0, ["sleep 0", "make", "sleep 60", "make"]),
        (9, 1, ["sleep 0", "make", "sleep 60", "make", "sleep 300", "make", "osascript"]),
    ],
)
def test_only_a_copy_that_never_worked_is_announced(
    tmp_path: Path, failures: int, status: int, calls: list[str]
) -> None:
    log = tmp_path / "log"
    programs = {
        "sleep": f'echo "sleep $1" >>{log}',
        "make": f'echo make >>{log}; [ "$(grep -c make {log})" -gt {failures} ]',
        "osascript": f"echo osascript >>{log}",
    }
    for name, script in programs.items():
        program = tmp_path / name
        program.write_text(f"#!/bin/sh\n{script}\n")
        program.chmod(0o755)
    path = f"{tmp_path}:/usr/bin:/bin"
    ended = subprocess.run(["/bin/sh", "-c", daily_copy.SCRIPT], env={"PATH": path}, check=False)
    assert ended.returncode == status
    assert log.read_text().splitlines() == calls
