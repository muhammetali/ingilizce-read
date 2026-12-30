import threading
from collections.abc import Iterator
from datetime import UTC, datetime, timedelta
from http.server import BaseHTTPRequestHandler, HTTPServer
from typing import ClassVar

import pytest

import ask_live


class Site(BaseHTTPRequestHandler):
    answers: ClassVar[dict[str, int]] = {}
    names: ClassVar[set[str]] = set()
    text = ""

    def do_GET(self) -> None:
        self.names.add(self.headers["User-Agent"])
        self.send_response(self.answers.get(self.path, 404))
        self.end_headers()
        self.wfile.write(self.text.encode())

    def log_message(self, *args: object) -> None:
        pass


@pytest.fixture
def site(monkeypatch: pytest.MonkeyPatch) -> Iterator[HTTPServer]:
    server = HTTPServer(("127.0.0.1", 0), Site)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    address = f"http://127.0.0.1:{server.server_port}"
    monkeypatch.setenv("API_BASE_URL", address)
    monkeypatch.setenv("CONTENT_BASE_URL", address)
    monkeypatch.setattr(ask_live, "PATIENCE", 0)
    monkeypatch.setattr("sys.argv", ["ask_live.py", "site"])
    Site.answers = {"/v1/health": 200, "/v1/courses.json": 200}
    Site.names = set()
    Site.text = ""
    yield server
    server.shutdown()
    server.server_close()


def test_all_is_well_when_both_answer(site: HTTPServer, capsys: pytest.CaptureFixture[str]) -> None:
    assert ask_live.main() == 0
    assert capsys.readouterr().out == "The API and its database: fine\nThe published stories: fine\n"
    assert Site.names == {"litline-watch"}


@pytest.mark.parametrize(
    ("path", "status", "what"),
    [("/v1/health", 503, "The API and its database"), ("/v1/courses.json", 404, "The published stories")],
)
def test_one_that_does_not_answer_is_named(
    site: HTTPServer, capsys: pytest.CaptureFixture[str], path: str, status: int, what: str
) -> None:
    Site.answers[path] = status
    assert ask_live.main() == 1
    [line] = [line for line in capsys.readouterr().out.splitlines() if not line.endswith(": fine")]
    assert line.startswith(f"{what}: ")
    assert str(status) in line


def test_nobody_there_is_a_problem_too(site: HTTPServer) -> None:
    site.shutdown()
    site.server_close()
    assert ask_live.main() == 1


@pytest.mark.parametrize(
    ("hours", "status", "alarm"),
    # Asked at half past eight: last night, the night before, and a server that never made one.
    [(4, 200, 0), (28, 200, 1), (4, 404, 1)],
)
def test_the_backup_has_to_be_that_of_last_night(
    site: HTTPServer, monkeypatch: pytest.MonkeyPatch, hours: int, status: int, alarm: int
) -> None:
    monkeypatch.setattr("sys.argv", ["ask_live.py", "backup"])
    Site.answers = {"/status/backup": status}
    Site.text = (datetime.now(UTC) - timedelta(hours=hours)).strftime("%Y-%m-%dT%H:%M:%SZ\n")
    assert ask_live.main() == alarm


def test_a_page_without_a_time_is_no_backup(site: HTTPServer, monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr("sys.argv", ["ask_live.py", "backup"])
    Site.answers = {"/status/backup": 200}
    assert ask_live.main() == 1


class Clock:
    now = 0.0

    def __call__(self) -> float:
        return self.now

    def sleep(self, seconds: float) -> None:
        self.now += seconds


@pytest.mark.parametrize(("away", "alarm"), [(30, None), (100, None), (300, "gone")])
def test_a_short_absence_is_no_alarm(away: int, alarm: str | None) -> None:
    clock = Clock()

    def problem(url: str) -> str | None:
        return "gone" if clock.now < away else None

    assert ask_live.stays_away("", problem, clock, clock.sleep) == alarm
    assert clock.now <= ask_live.PATIENCE
