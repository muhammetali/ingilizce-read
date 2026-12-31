import json
import os
import stat
import subprocess
from pathlib import Path

import pytest

from store_build import GOOGLE_TESTS, is_signed_for_the_shop, lost_constructors, objections, was_built_before

ROOT = Path(__file__).resolve().parents[2]
EXAMPLE = json.loads((ROOT / "mobile/env/example.json").read_text())
LIVE = {
    **{name: f"one of our own/{number}" for number, name in enumerate(EXAMPLE)},
    "APP_ENV": "prod",
    "API_BASE_URL": "https://api.example.org",
    "CONTENT_BASE_URL": "https://cdn.example.org",
    "SITE_BASE_URL": "https://example.org",
    "COURSE": "en-tr",
}


def test_the_values_of_the_live_app_may_go_into_the_shops():
    assert objections("android", LIVE, EXAMPLE, has_key=True) == []
    assert objections("ios", LIVE, EXAMPLE, has_key=False) == [], "the key is only for Google Play"


@pytest.mark.parametrize("name", [name for name in EXAMPLE if name.startswith("ADS_")])
def test_the_sample_ads_of_google_stay_out_of_the_shops(name):
    (found,) = objections("ios", LIVE | {name: EXAMPLE[name]}, EXAMPLE, has_key=False)
    assert name in found
    assert "sample" in found


@pytest.mark.parametrize(
    ("change", "reason"),
    [
        ({"APP_ENV": "dev"}, "APP_ENV"),
        ({"COURSE": ""}, "COURSE"),
        ({"API_BASE_URL": "http://api.example.org"}, "API_BASE_URL"),
        ({"CONTENT_BASE_URL": "https://localhost/content"}, "CONTENT_BASE_URL"),
    ],
    ids=["development", "empty", "not encrypted", "this computer"],
)
def test_values_that_are_not_those_of_the_live_app_are_named(change, reason):
    (found,) = objections("android", LIVE | change, EXAMPLE, has_key=True)
    assert reason in found


def test_a_value_that_is_missing_is_named():
    values = {name: value for name, value in LIVE.items() if name != "SITE_BASE_URL"}
    (found,) = objections("android", values, EXAMPLE, has_key=True)
    assert "SITE_BASE_URL" in found


def test_google_play_needs_the_key():
    (found,) = objections("android", LIVE, EXAMPLE, has_key=False)
    assert "tools/upload_key.sh" in found


def test_the_example_still_holds_the_sample_ads():
    assert all(GOOGLE_TESTS in value for name, value in EXAMPLE.items() if name.startswith("ADS_"))


def test_the_key_of_the_development_builds_is_recognized():
    assert is_signed_for_the_shop("Owner: CN=Litline\nIssuer: CN=Litline\n")
    assert not is_signed_for_the_shop("Owner: C=US, O=Android, CN=Android Debug\n")
    assert not is_signed_for_the_shop("Not a signed jar file\n")


def test_the_shops_never_get_two_apps_with_one_number():
    tags = {"app-1.0.0+1": "aaa", "app-1.0.0+2": "bbb"}
    assert "make store-release" in was_built_before("1.0.0+2", "ccc", tags)
    assert was_built_before("1.0.0+2", "bbb", tags) is None, "the same commit, for the other shop"
    assert was_built_before("1.0.0+3", "ccc", tags) is None


MAPPING = """\
# compiler: R8
androidx.work.impl.WorkDatabase_Impl -> androidx.work.impl.WorkDatabase_Impl:
    1:1:void clearAllTables():10:10 -> a
androidx.work.impl.Processor -> b2.c:
com.google.android.gms.ads.MobileAds -> com.google.android.gms.ads.MobileAds:
com.fixmob.litline.MainActivity -> com.fixmob.litline.MainActivity:
"""
USAGE = """\
androidx.work.impl.WorkDatabase_Impl:
    public void <init>()
    public void clearAllTables()
androidx.work.impl.Processor:
    public void <init>()
com.google.android.gms.ads.MobileAds:
    private void <init>()
com.fixmob.litline.MainActivity:
    public void <init>(int)
"""


def test_a_class_that_is_made_by_its_name_keeps_its_constructor():
    """The first build for Google Play closed itself at the start: R8 had taken this one out."""
    assert lost_constructors(MAPPING, USAGE) == ["androidx.work.impl.WorkDatabase_Impl"]
    assert lost_constructors(MAPPING, "") == []


@pytest.fixture
def make_key(tmp_path):
    """Runs tools/upload_key.sh with a key tool that only notes what it was asked."""
    tool = tmp_path / "bin/keytool"
    tool.parent.mkdir()
    tool.write_text(
        f'#!/bin/sh\necho "$@" >{tmp_path}/asked\necho "$UPLOAD_KEY_PASSWORD" >{tmp_path}/keys/upload.jks\n'
    )
    tool.chmod(0o755)
    environment = os.environ | {"PATH": f"{tool.parent}:{os.environ['PATH']}"}

    def run():
        command = [ROOT / "tools/upload_key.sh", tmp_path / "keys", tmp_path / "key.properties"]
        return subprocess.run(command, env=environment, capture_output=True, text=True, check=False)

    return run


def test_the_upload_key_is_made_once_and_its_password_is_never_shown(make_key, tmp_path):
    result = make_key()
    assert result.returncode == 0, result.stderr
    lines = dict(line.split("=", 1) for line in (tmp_path / "key.properties").read_text().splitlines())
    password = (tmp_path / "keys/upload.jks").read_text().strip()
    assert lines == {
        "storeFile": f"{tmp_path}/keys/upload.jks",
        "storePassword": password,
        "keyAlias": "upload",
        "keyPassword": password,
    }
    assert len(password) >= 32
    assert password not in result.stdout + result.stderr + (tmp_path / "asked").read_text()
    for path in (tmp_path / "key.properties", tmp_path / "keys/upload.jks", tmp_path / "keys"):
        assert not stat.S_IMODE(path.stat().st_mode) & 0o077, f"others can read {path}"

    again = make_key()
    assert again.returncode == 1
    assert (tmp_path / "keys/upload.jks").read_text().strip() == password, "the first key is still there"
