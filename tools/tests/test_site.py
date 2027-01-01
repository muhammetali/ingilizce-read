"""The pages of the site as they are written. What the server makes of them is tested in infra/caddy/test.sh."""

import json
import re
from pathlib import Path

import pytest

import design_tokens
import site_brand

SITE = Path(__file__).resolve().parents[2] / "site"
PAGES = sorted(SITE.glob("*.html"))
CSS = (SITE / "style.css").read_text()


def addresses(text: str) -> list[str]:
    return re.findall(r"\b(?:href|src|srcset)=\"([^\"]+)\"|url\(\"([^\"]+)\"\)", text)


def test_the_site_has_the_colours_and_signs_of_the_app(capsys):
    assert site_brand.main(["--check"]) == 0, capsys.readouterr().out


def test_the_colours_come_with_the_strength_of_the_highlighter():
    palette = """
        static const slate850 = Color(0xFF1B1E23);
        static const shade60 = Color(0x99000000);
        static const highlighterYellow = Color(0xFFFFE94A);
    """
    roles = """
        enum MarkerColor { yellow(Palette.highlighterYellow); }
        static const night = AppColors(
          paperRaised: Palette.slate850,
          scrim: Palette.shade60,
          markerOpacity: 0.26,
        );
    """
    tokens = design_tokens.read(palette, roles)
    assert site_brand.paper(tokens, "night") == {
        "paper-raised": "#1b1e23",
        "scrim": "rgb(0 0 0 / 0.6)",
        "marker": "rgb(255 233 74 / 0.26)",
    }
    with pytest.raises(ValueError, match="no white paper"):
        site_brand.paper(tokens, "white")


@pytest.mark.parametrize(
    "path", [*PAGES, *sorted((SITE / "parts").iterdir()), SITE / "style.css"], ids=lambda p: p.name
)
def test_every_address_leads_somewhere_and_nothing_is_loaded_from_elsewhere(path):
    text = path.read_text()
    for found in addresses(text):
        address = next(filter(None, found))
        if address.startswith("/"):
            target = SITE / address.removeprefix("/")
            assert address == "/" or target.is_file() or target.with_suffix(".html").is_file(), address
        elif address.startswith("https://"):
            # A link that a reader follows, or the name of the page itself; nothing that the browser fetches by itself.
            assert re.search(rf'<a href="{re.escape(address)}"|<link rel="canonical" href="{re.escape(address)}"', text)
        else:
            assert address.startswith("mailto:{{env "), address
    for name in re.findall(r"\{\{include \"/([^\"]+)\"\}\}", text):
        assert (SITE / name).is_file(), name


@pytest.mark.parametrize("path", PAGES, ids=lambda p: p.name)
def test_a_page_says_what_it_is(path):
    text = path.read_text()
    assert re.search(r'<html lang="(tr|en)">', text)
    assert re.search(r"<title>.+</title>", text)
    assert re.search(r'<meta name="description" content=".+">', text)
    assert text.count("<h1>") == 1
    # The browser would refuse both.
    assert "<script" not in text
    assert " style=" not in text


@pytest.mark.parametrize("name", ["gizlilik", "privacy", "kvkk"])
def test_the_texts_name_the_owner_only_through_the_settings(name):
    text = (SITE / f"{name}.html").read_text()
    assert '{{env "SITE_OWNER"}}' in text
    assert '{{env "SITE_CONTACT"}}' in text
    assert not re.search(r"\b[\w.]+@[\w.]+\.\w+", text)


def test_the_word_list_is_named_as_its_makers_ask_and_as_in_notice():
    notice = " ".join((SITE.parent / "NOTICE").read_text().split())
    citation = re.search(r"The CEFR-J Wordlist Version [\d.]+\. Compiled by .+? Foreign Studies\.", notice)
    address = re.search(r"https://www\.cefr-j\.org/\S+", notice)
    terms = (SITE / "kosullar.html").read_text()
    assert citation[0] in terms
    assert f'href="{address[0]}"' in terms
    assert "CEFR-J projesi Litline'ı resmî olarak onaylamaz" in terms


@pytest.mark.parametrize("text", ["privacy_policy_page", "update_page"])
def test_the_app_opens_a_page_that_is_there(text):
    for texts in (SITE.parent / "mobile/lib/l10n").glob("app_*.arb"):
        assert (SITE / f"{json.loads(texts.read_text())[text]}.html").is_file(), texts.name


def test_the_word_mark_is_as_large_as_in_the_app_and_as_it_is_drawn():
    header = (SITE / "parts/header.html").read_text()
    size = re.search(r'<img src="/brand/wordmark\.svg" alt="Litline" width="(\d+)" height="(\d+)">', header)
    width, height = map(int, size.groups())
    metrics = (SITE.parent / "packages/design_system/lib/src/metrics.dart").read_text()
    assert f"static const wordmark = Size({width}, {height});" in metrics
    # The browser keeps this room free until the drawing is there; afterwards nothing on the page moves.
    drawn = re.search(r'viewBox="\S+ \S+ ([\d.]+) ([\d.]+)"', (SITE / "brand/wordmark.svg").read_text())
    assert height == round(width * float(drawn[2]) / float(drawn[1]))


def test_only_one_part_says_where_the_app_is_to_be_had():
    """The front page and the page that an old version of the app opens. The shops are named in one place."""
    part = '{{include "/parts/stores.html"}}'
    for path in PAGES:
        text = path.read_text()
        assert (part in text) == (path.name in ("index.html", "guncelle.html")), path.name
        assert not re.search(r"apps\.apple\.com|play\.google\.com", text), path.name
    assert re.search(r"App Store.+Google Play", (SITE / "parts/stores.html").read_text())


def test_both_languages_of_the_privacy_policy_have_the_same_parts():
    turkish, english = ((SITE / f"{name}.html").read_text() for name in ("gizlilik", "privacy"))
    for tag in ("<h2>", "<p>", "<li>"):
        assert turkish.count(tag) == english.count(tag), tag


def test_the_marker_goes_over_the_words_one_after_the_other():
    lines = re.findall(r'<p class="read" lang="en">(.*)</p>', (SITE / "index.html").read_text())
    words = [line.count("<span") for line in lines]
    before = [int(number) for number in re.findall(r"--before: (\d+);", CSS)]
    # A breath as long as a word follows every sentence.
    assert before == [sum(words[:line]) + line for line in range(len(words))]
    assert [int(number) for number in re.findall(r"--word: (\d+);", CSS)] == list(range(max(words)))
