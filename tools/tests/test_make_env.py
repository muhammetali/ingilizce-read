import subprocess
from pathlib import Path

import pytest

SCRIPT = Path(__file__).resolve().parents[1] / "make_env.sh"
EXAMPLE = "# A comment\nSECRET_KEY=change-me\nPASSWORD=change-me\nURL=postgres://user:${PASSWORD}@db/name\nEMPTY=\n"


@pytest.fixture
def folder(tmp_path):
    (tmp_path / ".env.example").write_text(EXAMPLE)
    return tmp_path


def run(folder):
    return subprocess.run(["sh", str(SCRIPT), str(folder)], capture_output=True, text=True, check=False)


def values(folder):
    lines = (folder / ".env").read_text().splitlines()
    return dict(line.split("=", 1) for line in lines if "=" in line)


def test_a_new_file_gets_a_different_random_value_for_every_placeholder(folder):
    result = run(folder)
    assert result.returncode == 0, result.stderr
    made = values(folder)
    assert len(made["SECRET_KEY"]) == len(made["PASSWORD"]) == 64
    assert made["SECRET_KEY"] != made["PASSWORD"]
    assert made["URL"] == "postgres://user:${PASSWORD}@db/name"
    assert made["EMPTY"] == ""
    assert made["SECRET_KEY"] not in result.stdout + result.stderr


def test_only_the_owner_can_read_the_file_and_no_draft_is_left(folder):
    run(folder)
    assert (folder / ".env").stat().st_mode & 0o777 == 0o600
    assert sorted(path.name for path in folder.iterdir()) == [".env", ".env.example"]


def test_a_complete_file_is_left_alone(folder):
    run(folder)
    before = (folder / ".env").read_text()
    assert run(folder).returncode == 0
    assert (folder / ".env").read_text() == before


def test_a_file_without_a_new_variable_is_reported_by_name_and_not_changed(folder):
    (folder / ".env").write_text("SECRET_KEY=mine\nURL=x\nEMPTY=\n")
    result = run(folder)
    assert result.returncode == 1
    assert "  PASSWORD\n" in result.stderr
    assert "SECRET_KEY" not in result.stderr
    assert "mine" not in result.stderr
    assert (folder / ".env").read_text() == "SECRET_KEY=mine\nURL=x\nEMPTY=\n"
