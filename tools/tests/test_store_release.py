import re
from pathlib import Path

import pytest

from store_release import next_version, version_in, with_version

PUBSPEC = "name: litline\nversion: 1.0.0+2\n\nenvironment:\n  sdk: ^3.12.0\ndependencies:\n  drift: 2.36.0\n"
BUILT = {"app-1.0.0+1", "app-1.0.0+2"}


def test_a_build_after_the_last_one_gets_the_next_number():
    """The shops take every number only once. The name stays: the shops have not published it yet."""
    assert next_version("1.0.0+2", BUILT) == "1.0.0+3"


def test_what_follows_a_published_version_gets_a_new_name():
    assert next_version("1.0.0+2", BUILT | {"v1.0.0"}) == "1.0.1+3"
    assert next_version("1.4.9+31", {"app-1.4.9+31", "v1.4.9"}) == "1.4.10+32"


def test_a_version_that_was_never_built_is_used_first():
    """So a release that was interrupted goes on where it stopped."""
    assert next_version("1.0.1+3", BUILT | {"v1.0.0"}) == "1.0.1+3"


def test_the_number_is_never_one_that_was_already_built():
    """A branch may still have an old number."""
    assert next_version("1.0.0+2", BUILT | {"app-1.0.1+5", "v1.0.0"}) == "1.0.1+6"
    assert next_version("1.0.0+3", BUILT | {"app-1.0.1+5", "v1.0.0"}) == "1.0.1+6"


def test_a_bigger_step_is_named_by_hand():
    assert next_version("1.0.0+2", BUILT | {"v1.0.0"}, wanted="1.1.0") == "1.1.0+3"
    assert next_version("1.1.0+3", BUILT | {"v1.0.0"}, wanted="1.1.0") == "1.1.0+3", "started a second time"


@pytest.mark.parametrize("wanted", ["1.0.0", "0.9.0", "1.1", "1.1.0+7", "next"])
def test_a_name_the_shops_would_refuse_is_refused_here(wanted):
    with pytest.raises(ValueError, match=re.escape(wanted)):
        next_version("1.0.0+2", BUILT | {"v1.0.0"}, wanted=wanted)


def test_only_the_line_with_the_version_changes():
    changed = with_version(PUBSPEC, "1.0.1+3")
    assert version_in(changed) == "1.0.1+3"
    assert changed.replace("1.0.1+3", "1.0.0+2") == PUBSPEC


def test_the_app_has_a_version_that_can_be_raised():
    pubspec = (Path(__file__).resolve().parents[2] / "mobile/pubspec.yaml").read_text()
    assert re.fullmatch(r"\d+\.\d+\.\d+\+\d+", version_in(pubspec))
