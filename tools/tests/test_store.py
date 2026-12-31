"""What the shops say about their pictures, as far as it can be seen before the pictures are made."""

import re
from pathlib import Path

import pytest

from store import make_store
from store.pictures import BANNER, PICTURES

ROOT = Path(__file__).resolve().parents[2]
# Google Play and Apple turn pictures down that promise a rank or a price, or that name another shop or system.
UNWANTED = re.compile(
    r"ücretsiz|bedava|en iyi|bir numara|\b1\b|#|%|indir|iphone|ipad|android|google|apple", re.IGNORECASE
)


@pytest.mark.parametrize("picture", [*PICTURES, BANNER], ids=lambda picture: picture.get("name", "banner"))
def test_every_picture_has_its_drawing_and_words_that_the_shops_take(picture):
    assert (make_store.ART / f"{picture['art']}.webp").is_file()
    assert make_store.title_of(picture).count("<mark>") == 1
    assert not UNWANTED.search(" ".join([*picture["title"], picture.get("badge", "")]))


def test_the_screens_are_those_that_the_app_is_photographed_in():
    test = (ROOT / "mobile/integration_test/store_test.dart").read_text()
    taken = set(re.findall(r"look\(tester, '([a-z]+)'\)", test))
    assert {picture["screen"] for picture in PICTURES} <= taken


def test_the_names_are_different_and_there_are_enough_pictures():
    names = [picture["name"] for picture in PICTURES]
    assert len(set(names)) == len(names)
    assert max(shape.most for shape in make_store.SHAPES.values()) >= len(names) >= make_store.SHAPES["play"].most


def test_no_picture_is_too_long_for_google_play():
    shape = make_store.SHAPES["play"]
    assert (shape.height, shape.width) == (1920, 1080)


def test_the_colours_are_those_of_the_app():
    tones = make_store.colors()
    assert {picture["ground"] for picture in PICTURES} <= tones.keys()
    assert all(re.fullmatch(r"#[0-9a-fA-F]{6}", tone) for tone in tones.values())


def test_a_mark_that_is_not_in_the_title_is_noticed():
    with pytest.raises(ValueError, match="has to be in the title once"):
        make_store.title_of({"title": ["Bir", "iki"], "mark": "üç"})
