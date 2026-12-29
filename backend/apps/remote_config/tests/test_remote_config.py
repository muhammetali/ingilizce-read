import pytest
from django.core.exceptions import ValidationError
from django.core.management import call_command

from apps.remote_config.models import ConfigEntry, defaults
from apps.remote_config.services import seed_remote_config

pytestmark = pytest.mark.django_db


def test_the_first_run_adds_every_key_and_the_second_none(capsys):
    call_command("seed_remote_config")
    assert capsys.readouterr().out.split() == [word for key in defaults() for word in (key, "added")]
    assert dict(ConfigEntry.objects.values_list("key", "value")) == {
        key: entry["value"] for key, entry in defaults().items()
    }
    call_command("seed_remote_config")
    assert capsys.readouterr().out == "Nothing to add.\n"


def test_a_value_changed_in_the_panel_stays():
    seed_remote_config()
    ConfigEntry.objects.filter(key="review_daily_limit").update(value=50)
    ConfigEntry.objects.filter(key="ads_enabled").delete()
    assert seed_remote_config() == ["ads_enabled"]
    assert ConfigEntry.objects.get(key="review_daily_limit").value == 50


def test_ads_start_switched_off():
    assert defaults()["ads_enabled"]["value"] is False


@pytest.mark.parametrize(
    ("key", "value"),
    [
        ("review_daily_limit", "30"),
        ("review_daily_limit", True),
        ("review_daily_limit", 30.5),
        ("review_daily_limit", -1),
        ("review_daily_limit", None),
        ("ads_enabled", 1),
        ("ads_enabled", "false"),
        ("no_such_key", 1),
    ],
)
def test_a_value_the_app_cannot_read_is_refused(key, value):
    with pytest.raises(ValidationError):
        ConfigEntry(key=key, value=value).full_clean()


@pytest.mark.parametrize(("key", "value"), [("review_daily_limit", 0), ("ads_enabled", True), ("ads_enabled", False)])
def test_a_good_value_passes(key, value):
    ConfigEntry(key=key, value=value).full_clean()
