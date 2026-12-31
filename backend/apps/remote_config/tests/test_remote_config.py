import pytest
from django.core.exceptions import ValidationError
from django.core.management import call_command

from apps.remote_config.models import NEWEST_STORE_BUILD, OLDEST_BUILD, ConfigEntry, defaults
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


def changed(key, value):
    """The row of the panel with another value, not saved yet."""
    entry = ConfigEntry.objects.get(key=key)
    entry.value = value
    return entry


def save(key, value):
    entry = changed(key, value)
    entry.full_clean()
    entry.save()


def test_both_ends_of_the_versions_are_settings_and_start_at_the_first_build():
    assert defaults()[OLDEST_BUILD]["value"] == defaults()[NEWEST_STORE_BUILD]["value"] == 1


def test_nobody_is_sent_to_a_version_that_the_shops_do_not_have():
    seed_remote_config()
    # One digit too many would lock every phone out, on a screen that leads nowhere.
    for value in (2, 10):
        with pytest.raises(ValidationError, match="iki mağazada da yayında olan en yeni sürüm 1"):
            changed(OLDEST_BUILD, value).full_clean()

    save(NEWEST_STORE_BUILD, 3)
    save(OLDEST_BUILD, 3)
    with pytest.raises(ValidationError, match="en yeni sürüm 3"):
        changed(OLDEST_BUILD, 4).full_clean()


def test_the_newest_version_of_the_shops_is_never_below_the_oldest_that_works():
    seed_remote_config()
    save(NEWEST_STORE_BUILD, 3)
    save(OLDEST_BUILD, 2)
    with pytest.raises(ValidationError, match="desteklenen en eski sürüm 2"):
        changed(NEWEST_STORE_BUILD, 1).full_clean()
    save(NEWEST_STORE_BUILD, 2)


def test_the_limit_holds_before_the_settings_are_in_the_database():
    with pytest.raises(ValidationError, match="en yeni sürüm 1"):
        ConfigEntry(key=OLDEST_BUILD, value=2).full_clean()
    ConfigEntry(key=OLDEST_BUILD, value=1).full_clean()
