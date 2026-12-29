import pytest
from django.core.exceptions import ImproperlyConfigured

from config import env


@pytest.mark.parametrize("value", [None, "", "  "])
def test_a_missing_or_empty_required_variable_is_named(monkeypatch, value):
    monkeypatch.delenv("SOME_KEY", raising=False)
    if value is not None:
        monkeypatch.setenv("SOME_KEY", value)
    with pytest.raises(ImproperlyConfigured, match="SOME_KEY"):
        env.required("SOME_KEY")


def test_an_optional_variable_falls_back_when_it_is_empty(monkeypatch):
    monkeypatch.setenv("SOME_KEY", "")
    assert env.optional("SOME_KEY", "fallback") == "fallback"


@pytest.mark.parametrize(
    ("value", "expected"), [("true", True), ("1", True), ("False", False), ("0", False), ("", True)]
)
def test_booleans(monkeypatch, value, expected):
    monkeypatch.setenv("SOME_FLAG", value)
    assert env.boolean("SOME_FLAG", default=True) is expected


def test_a_boolean_that_is_neither_is_refused(monkeypatch):
    monkeypatch.setenv("SOME_FLAG", "yes please")
    with pytest.raises(ImproperlyConfigured, match="SOME_FLAG"):
        env.boolean("SOME_FLAG", default=True)


def test_an_unknown_choice_lists_the_allowed_ones(monkeypatch):
    monkeypatch.setenv("SOME_CHOICE", "other")
    with pytest.raises(ImproperlyConfigured, match="SOME_CHOICE must be one of: a, b"):
        env.choice("SOME_CHOICE", {"b", "a"})


def test_items_are_trimmed(monkeypatch):
    monkeypatch.setenv("SOME_LIST", "one, two ,,three")
    assert env.items("SOME_LIST") == ["one", "two", "three"]


def test_a_database_url_is_split_into_its_parts(monkeypatch):
    monkeypatch.setenv("SOME_URL", "postgres://user:p%40ss@db.example:6543/stories")
    assert env.database("SOME_URL") == {
        "ENGINE": "django.db.backends.postgresql",
        "HOST": "db.example",
        "PORT": 6543,
        "NAME": "stories",
        "USER": "user",
        "PASSWORD": "p@ss",
    }


@pytest.mark.parametrize(
    "value",
    ["mysql://user:hidden@db/stories", "postgres://user:hidden@db", "postgres://user:hidden@db:port/stories", "hidden"],
)
def test_a_wrong_database_url_is_refused_without_showing_it(monkeypatch, value):
    monkeypatch.setenv("SOME_URL", value)
    with pytest.raises(ImproperlyConfigured, match="SOME_URL") as caught:
        env.database("SOME_URL")
    assert "hidden" not in str(caught.value)
    assert caught.value.__cause__ is None
