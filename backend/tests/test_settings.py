"""The settings modules, loaded in a fresh process the way the server loads them."""

import secrets
import subprocess
import sys

import pytest
from django.core.management import call_command

COMPLETE = {
    "SECRET_KEY": "only-for-this-test",
    "ALLOWED_HOSTS": "api.example",
    "ADMIN_PATH": "hidden-door",
    "DATABASE_URL": "postgres://user:password@db:5432/stories",
    "WORK_STORAGE_DIR": "/data/work",
    "PUBLISH_STORAGE": "filesystem",
    "PUBLISH_DIR": "/data/publish",
    "CONTENT_PUBLIC_BASE_URL": "https://content.example",
    "LLM_PROVIDER": "fake",
    "PARSER_PROVIDER": "fake",
}


def run(*arguments: str, variables: dict[str, str]) -> subprocess.CompletedProcess[str]:
    return subprocess.run([sys.executable, *arguments], env=variables, capture_output=True, text=True, check=False)


def load(module: str, variables: dict[str, str]) -> subprocess.CompletedProcess[str]:
    return run("-c", f"import {module} as s; print(s.DEBUG, s.ADMIN_PATH)", variables=variables)


def test_production_loads_with_debugging_off():
    result = load("config.settings.prod", COMPLETE)
    assert result.stdout == "False hidden-door\n", result.stderr


def test_django_has_nothing_to_say_against_the_production_settings():
    variables = COMPLETE | {"DJANGO_SETTINGS_MODULE": "config.settings.prod", "SECRET_KEY": secrets.token_hex(32)}
    result = run("manage.py", "check", "--deploy", "--fail-level", "INFO", variables=variables)
    assert result.returncode == 0, result.stderr


@pytest.mark.parametrize("name", sorted(COMPLETE))
def test_production_does_not_start_without_a_required_variable(name):
    result = load("config.settings.prod", {key: value for key, value in COMPLETE.items() if key != name})
    assert result.returncode != 0
    assert f"The environment variable {name} is missing" in result.stderr


@pytest.mark.parametrize(
    ("choice", "missing"),
    [
        ({"LLM_PROVIDER": "anthropic"}, "LLM_MODEL"),
        ({"LLM_PROVIDER": "anthropic", "LLM_MODEL": "m", "LLM_EFFORT": "low"}, "ANTHROPIC_API_KEY"),
    ],
)
def test_choosing_a_service_requires_its_variables(choice, missing):
    result = load("config.settings.prod", COMPLETE | choice)
    assert f"The environment variable {missing} is missing" in result.stderr


def accepted(name: str) -> list[str]:
    """What the settings take for a variable, as they say it themselves when they are given something else."""
    result = load("config.settings.prod", COMPLETE | {name: "no-such-thing"})
    start = f"The environment variable {name} must be one of: "
    assert result.returncode != 0
    assert start in result.stderr, result.stderr
    return result.stderr.split(start)[1].split(".")[0].split(", ")


def test_a_storage_that_nobody_wrote_is_refused_at_the_start():
    result = load("config.settings.prod", COMPLETE | {"PUBLISH_STORAGE": "s3"})
    assert result.returncode != 0
    assert "The environment variable PUBLISH_STORAGE must be one of: filesystem." in result.stderr


def test_every_storage_that_the_settings_accept_is_written():
    """Whoever adds a kind to the settings adds its class, and here the variables that it asks for."""
    kinds = accepted("PUBLISH_STORAGE")
    assert "filesystem" in kinds
    ask = "import django; django.setup(); from apps.publishing.storage import publish_storage as s; print(s().root)"
    for kind in kinds:
        variables = COMPLETE | {"PUBLISH_STORAGE": kind, "DJANGO_SETTINGS_MODULE": "config.settings.prod"}
        result = run("-c", ask, variables=variables)
        assert result.returncode == 0, f"{kind}: {result.stderr}"


def test_tests_never_use_a_real_provider(settings):
    assert (settings.LLM_PROVIDER, settings.PARSER_PROVIDER) == ("fake", "fake")


@pytest.mark.django_db
def test_every_model_change_has_its_migration():
    call_command("makemigrations", check=True, dry_run=True)


@pytest.mark.django_db
def test_the_admin_panel_opens_in_turkish(client, settings):
    response = client.get(f"/{settings.ADMIN_PATH}/login/")
    assert response.status_code == 200
    assert "Parola" in response.content.decode()
