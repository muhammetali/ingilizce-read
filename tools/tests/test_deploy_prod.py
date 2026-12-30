import json

import pytest

from deploy_prod import main, objections


def answers(changes="", branches="origin/main", runs=("success",)):
    def output_of(program, command, *_):
        if program == "gh":
            return json.dumps([{"conclusion": conclusion} for conclusion in runs])
        return {"status": changes, "branch": branches}[command]

    return output_of


def test_a_commit_that_passed_every_check_may_go_out():
    assert objections("abc", answers()) == []
    assert objections("abc", answers(runs=("success", "failure"))) == [], "the newest run counts"


@pytest.mark.parametrize(
    ("state", "reason"),
    [
        ({"changes": " M Makefile"}, "not in the commit"),
        ({"branches": ""}, "not on GitHub"),
        ({"runs": ()}, "not passed"),
        ({"runs": ("failure", "success")}, "not passed"),
        ({"runs": ("",)}, "not passed"),
    ],
    ids=["changes", "not pushed", "never checked", "failed", "still running"],
)
def test_any_other_stays_here(state, reason):
    (found,) = objections("abc", answers(**state))
    assert reason in found


def test_without_the_name_of_a_server_nothing_happens(monkeypatch, capsys):
    monkeypatch.delenv("SERVER", raising=False)
    assert main() == 1
    assert "SERVER is missing" in capsys.readouterr().err


@pytest.mark.parametrize(("typed", "deployed"), [("abc", True), ("yes", False), ("", False)])
def test_only_the_typed_version_goes_out(monkeypatch, typed, deployed):
    calls = []
    monkeypatch.setenv("SERVER", "somewhere")
    monkeypatch.setattr("deploy_prod.output_of", lambda *_: "abc")
    monkeypatch.setattr("deploy_prod.objections", lambda _: [])
    monkeypatch.setattr("builtins.input", lambda _: typed)
    monkeypatch.setattr(
        "deploy_prod.subprocess.run",
        lambda command, **_: calls.append(command[1:]) or type("Done", (), {"returncode": 0}),
    )
    assert main() == (0 if deployed else 1)
    assert calls == ([["abc", "deploy"]] if deployed else [])
