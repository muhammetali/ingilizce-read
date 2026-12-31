import pytest
from django.core.cache import cache

from apps.remote_config.models import ConfigEntry, defaults
from apps.remote_config.services import seed_remote_config

pytestmark = pytest.mark.django_db

FIRST_VALUES = {key: entry["value"] for key, entry in defaults().items()}


def test_the_app_gets_every_setting_without_a_login(client):
    seed_remote_config()
    response = client.get("/v1/config")
    assert response.status_code == 200
    assert response.json() == FIRST_VALUES
    assert response["Cache-Control"] == "public, max-age=300"


def test_a_value_changed_in_the_panel_reaches_the_app(client):
    seed_remote_config()
    ConfigEntry.objects.filter(key="review_daily_limit").update(value=50)
    assert client.get("/v1/config").json() == FIRST_VALUES | {"review_daily_limit": 50}


def test_a_missing_or_hidden_setting_has_its_first_value(client):
    ConfigEntry.objects.create(key="review_daily_limit", value=50, is_public=False)
    assert client.get("/v1/config").json() == FIRST_VALUES


def test_a_version_that_the_shops_do_not_have_is_asked_of_nobody(client):
    """Whatever was written past the panel: the app would show a screen that nobody can leave."""
    seed_remote_config()
    ConfigEntry.objects.filter(key="min_supported_build").update(value=99)
    assert client.get("/v1/config").json() == FIRST_VALUES


def test_the_oldest_version_follows_the_newest_of_the_shops(client):
    seed_remote_config()
    ConfigEntry.objects.filter(key="newest_store_build").update(value=3)
    ConfigEntry.objects.filter(key="min_supported_build").update(value=99)
    assert client.get("/v1/config").json() == FIRST_VALUES | {"newest_store_build": 3, "min_supported_build": 3}
    # A hidden one counts as its first value, which asks the least.
    ConfigEntry.objects.filter(key="newest_store_build").update(is_public=False)
    cache.clear()
    assert client.get("/v1/config").json() == FIRST_VALUES


def test_the_database_is_asked_once_a_minute(client, django_assert_num_queries):
    client.get("/v1/config")
    with django_assert_num_queries(0):
        client.get("/v1/config")


def test_a_failure_has_the_common_form_and_is_not_kept(client, monkeypatch, caplog):
    def broken(**_):
        raise RuntimeError("secret detail")

    monkeypatch.setattr(ConfigEntry.objects, "filter", broken)
    response = client.get("/v1/config")
    assert response.status_code == 500
    assert response.json()["error"]["code"] == "internal_error"
    assert "secret detail" not in response.content.decode()
    assert response["Cache-Control"] == "no-store"
    assert "secret detail" in caplog.text
