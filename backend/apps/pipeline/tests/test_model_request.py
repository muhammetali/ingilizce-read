"""The command with which an assistant answers the production line."""

import io
import json
import sys

import pytest
from django.core.management import CommandError, call_command

from apps.pipeline.providers import manual

ASKED = {"purpose": "story", "system": "You write.", "user": "Write a story.", "schema": {"type": "object"}}


@pytest.fixture(autouse=True)
def folder(settings, tmp_path):
    settings.WORK_STORAGE_DIR = tmp_path
    manual.requests_folder().mkdir()
    return manual.requests_folder()


def ask(folder, key="a1", **changes):
    (folder / f"{key}.request.json").write_text(json.dumps(ASKED | changes))


def run(monkeypatch, *arguments, typed=""):
    monkeypatch.setattr(sys, "stdin", io.StringIO(typed))
    out = io.StringIO()
    call_command("model_request", *arguments, "--wait=0", stdout=out)
    return out.getvalue()


def test_what_is_asked_is_shown(folder, monkeypatch):
    assert "Nothing is asked." in run(monkeypatch)
    ask(folder)
    shown = run(monkeypatch)
    assert all(part in shown for part in ("story", "You write.", "Write a story.", '"type": "object"'))


def test_an_answer_lies_beside_its_request_and_the_next_one_is_shown(folder, monkeypatch):
    ask(folder)
    assert "Nothing is asked." in run(monkeypatch, "--answer", typed='{"title": "Çanta"}')
    assert json.loads((folder / "a1.answer.json").read_text()) == {"title": "Çanta"}
    assert {file.name for file in folder.iterdir()} == {"a1.request.json", "a1.answer.json"}, "no half of an answer"

    ask(folder, key="b2", user="Write another.")
    assert "Write another." in run(monkeypatch)


@pytest.mark.parametrize("typed", ["", "{", "Here it is: {}"])
def test_what_is_not_json_is_not_passed_on(folder, monkeypatch, typed):
    ask(folder)
    with pytest.raises(CommandError, match="not JSON"):
        run(monkeypatch, "--answer", typed=typed)
    assert not list(folder.glob("*.answer.json"))


def test_there_is_no_answer_without_a_request(monkeypatch):
    with pytest.raises(CommandError, match="Nothing is asked"):
        run(monkeypatch, "--answer", typed="{}")
