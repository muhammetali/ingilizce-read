import time

import pytest

import measure_frames as measure

LOCKED = "Current device lock state:\n• passcodeRequired: true\n• unlockedSinceBoot: true\n"
UNLOCKED = "Current device lock state:\n• passcodeRequired: false\n• unlockedSinceBoot: true\n"

TABLES = """\
  sl  local_address rem_address   st tx_queue rx_queue tr tm->when retrnsmt   uid  timeout inode
   0: 0100007F:9D69 00000000:0000 0A 00000000:00000000 00:00000000 00000000 10782        0 11 1
   1: 0100007F:1F90 0100007F:9D69 01 00000000:00000000 00:00000000 00000000 10782        0 12 1
   2: 0100007F:FB38 00000000:0000 0A 00000000:00000000 00:00000000 00000000 10701        0 13 1
"""


def test_the_port_is_the_one_our_app_listens_on():
    assert measure.listening_port(TABLES, "10782") == 40297
    assert measure.listening_port(TABLES, "10701") == 64312
    assert measure.listening_port(TABLES, "10001") is None


def test_an_open_connection_is_not_a_listening_port():
    connected_only = "\n".join(line for line in TABLES.splitlines() if " 0A " not in line)
    assert measure.listening_port(connected_only, "10782") is None


def test_frames_are_judged_by_the_screen_of_the_phone():
    part = {"frame_build_times": [1000] * 99 + [10000], "frame_rasterizer_times": [2000] * 100}
    data = {"open_ms": 60, "reading": part, "jumping": part, "scrolling": part}
    fast = measure.summary({**data, "refresh_rate": 120.0})
    slow = measure.summary({**data, "refresh_rate": 60.0})
    assert "over budget 1" in fast[1]
    assert "worst  10.0" in fast[1]
    assert "over budget 0" in slow[1]
    assert len(fast) == 7


@pytest.fixture
def phone(monkeypatch, tmp_path):
    calls = []

    class Phone:
        def __init__(self, device):
            calls.append(device)

        def build(self, keep):
            calls.append("build")

        def measure(self):
            calls.append("measure")
            raise RuntimeError("no connection")

        def restore(self, keep):
            calls.append("restore")

    monkeypatch.setattr(measure, "Android", Phone)
    monkeypatch.setattr(measure, "RESULT", tmp_path / "result.json")
    monkeypatch.setattr("sys.argv", ["measure_frames.py", "android", "serial"])
    return calls


def test_the_normal_app_comes_back_when_measuring_fails(phone):
    with pytest.raises(RuntimeError, match="no connection"):
        measure.main()
    assert phone == ["serial", "build", "measure", "restore"]


def test_measuring_leaves_the_data_of_the_app_on_the_iphone(monkeypatch):
    commands = []
    monkeypatch.setattr(measure, "run", lambda *command, **_: commands.append(command) or UNLOCKED)
    measure.IPhone("udid").measure()
    # Without it `flutter drive` removes the app when it is done, and what the reader did with it.
    assert "--keep-app-running" in commands[-1]


def test_measuring_waits_until_the_iphone_is_unlocked(monkeypatch):
    """It locks itself while the app is being built, and an app cannot be opened then."""
    answers = [LOCKED, LOCKED, UNLOCKED, ""]
    commands = []
    monkeypatch.setattr(measure.time, "sleep", lambda _: None)
    monkeypatch.setattr(measure, "run", lambda *command, **_: commands.append(command) or answers.pop(0))
    measure.IPhone("udid").measure()
    assert ["lockState" in command for command in commands] == [True, True, True, False]
    # What was built before, or the phone would wait for another build and lock itself again.
    assert any(part.startswith("--use-application-binary=") for part in commands[-1])


def test_an_iphone_that_stays_locked_is_not_measured(monkeypatch):
    monkeypatch.setattr(measure.time, "sleep", lambda _: None)
    monkeypatch.setattr(measure, "run", lambda *command, **_: LOCKED if "lockState" in command else pytest.fail("ran"))
    with pytest.raises(RuntimeError, match="unlock"):
        measure.IPhone("udid").measure()


def test_a_command_that_hangs_is_stopped_with_its_children(monkeypatch, tmp_path):
    monkeypatch.setattr(measure, "APP_DIR", tmp_path)
    started = time.monotonic()
    with pytest.raises(Exception, match="timed out"):
        measure.run("sh", "-c", "(sleep 3; touch late) & wait", limit=1)
    assert time.monotonic() - started < 2.5
    time.sleep(2.5)
    assert not (tmp_path / "late").exists()


def test_the_team_id_never_reaches_a_report(monkeypatch, tmp_path):
    monkeypatch.setattr(measure, "APP_DIR", tmp_path)
    with pytest.raises(RuntimeError) as failure:
        measure.run("sh", "-c", "echo 'specified development team: XYZ'; echo broken; exit 1")
    assert "broken" in str(failure.value)
    assert "XYZ" not in str(failure.value).split("failed:")[1]
