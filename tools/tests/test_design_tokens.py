"""The scripts read the colours of the app from its Dart source, in one way."""

import re

import pytest

import design_tokens

PALETTE = """
    static const white = Color(0xFFFFFFFF);
    static const blue600 = Color(0xFF1F45B0);
    static const shade40 = Color(0x66000000);
    static const highlighterYellow = Color(0xFFFFE94A);
"""
ROLES = """
    enum MarkerColor {
      yellow(Palette.highlighterYellow);
    }
    static const white = AppColors(
      brightness: Brightness.light,
      paperRaised: Palette.white,
      pen: Palette.blue600,
      scrim: Palette.shade40,
      markerOpacity: 0.85,
    );
"""


def test_a_role_is_the_colour_that_the_palette_has_under_its_name():
    tokens = design_tokens.read(PALETTE, ROLES)
    paper = tokens.paper("white")
    assert paper.roles == {"paperRaised": "FFFFFFFF", "pen": "FF1F45B0", "scrim": "66000000"}
    assert paper.marker_opacity == 0.85
    assert tokens.markers == {"yellow": "FFFFE94A"}
    assert design_tokens.hex_color(paper.roles["pen"]) == "#1F45B0"
    assert design_tokens.css_color(paper.roles["pen"]) == "#1f45b0"
    assert design_tokens.css_color(paper.roles["scrim"]) == "rgb(0 0 0 / 0.4)"
    assert design_tokens.css_color(tokens.markers["yellow"], paper.marker_opacity) == "rgb(255 233 74 / 0.85)"


@pytest.mark.parametrize(
    ("roles", "message"),
    [
        (ROLES.replace("Palette.blue600", "Palette.blue601"), "blue601, which the palette does not have"),
        (ROLES.replace("Palette.blue600", "Color(0xFF1F45B0)"), "the white paper in colors.dart does not look"),
        (ROLES.replace("markerOpacity: 0.85,", ""), "the white paper in colors.dart does not look"),
        (ROLES.replace("static const white = AppColors", "static const white = Other"), "no papers or no highlighters"),
        (ROLES.replace("yellow(Palette.highlighterYellow);", ";"), "no papers or no highlighters"),
    ],
)
def test_a_source_that_does_not_look_as_it_used_to_is_noticed(roles, message):
    with pytest.raises(ValueError, match=message):
        design_tokens.read(PALETTE, roles)


def test_an_empty_palette_and_a_colour_that_lets_through_are_noticed():
    with pytest.raises(ValueError, match="palette has no colours"):
        design_tokens.read("", ROLES)
    with pytest.raises(ValueError, match="no straw paper"):
        design_tokens.read(PALETTE, ROLES).paper("straw")
    with pytest.raises(ValueError, match="lets through"):
        design_tokens.hex_color("66000000")


def test_the_app_has_three_papers_with_the_same_roles_and_no_colour_twice():
    tokens = design_tokens.read()
    assert set(tokens.papers) == {"white", "straw", "night"}
    roles = [set(paper.roles) for paper in tokens.papers.values()]
    assert roles[0] == roles[1] == roles[2]
    assert {"paper", "ink", "pencil", "pen", "action", "onAction", "rule", "scrim", "shadow", "pressed"} <= roles[0]
    assert set(tokens.markers) == {"yellow", "green", "pink", "orange", "blue"}
    assert len(set(tokens.palette.values())) == len(tokens.palette)
    assert all(re.fullmatch(r"[0-9A-F]{8}", argb) for argb in tokens.palette.values())


def test_every_colour_of_the_palette_has_a_job():
    """A colour that nothing uses would be a colour that nobody decided on."""
    tokens = design_tokens.read()
    used = {argb for paper in tokens.papers.values() for argb in paper.roles.values()} | set(tokens.markers.values())
    idle = {name for name, argb in tokens.palette.items() if argb not in used}
    assert idle == set()


def test_the_navy_of_the_sign_is_the_filled_control_of_the_light_papers():
    tokens = design_tokens.read()
    sign = (design_tokens.DESIGN / "brand/icon.svg").read_text().upper()
    navy = tokens.palette["blue900"]
    assert design_tokens.hex_color(navy) in sign
    assert [tokens.papers[paper].roles["action"] for paper in ("white", "straw")] == [navy, navy]
