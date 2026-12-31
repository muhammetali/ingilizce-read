"""Usage: python tools/design_tokens.py

What the scripts know of the design system: the colours of the app, read from the Dart source of
packages/design_system. The palette has every colour by its name; each paper gives every role one of them. Every script
that needs a colour of the app asks here, so that the source is read in one way only. Run by itself it prints them.
"""

import re
import sys
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DESIGN = ROOT / "packages/design_system"
PALETTE = DESIGN / "lib/src/palette.dart"
ROLES = DESIGN / "lib/src/colors.dart"


@dataclass(frozen=True)
class Paper:
    """What each role is on one paper, as AARRGGBB, and how strong the highlighter is behind words."""

    roles: dict[str, str]
    marker_opacity: float


@dataclass(frozen=True)
class Tokens:
    """Colours as AARRGGBB, by their names in the app."""

    palette: dict[str, str]
    papers: dict[str, Paper]
    markers: dict[str, str]

    def paper(self, name: str) -> Paper:
        if name not in self.papers:
            raise ValueError(f"colors.dart has no {name} paper")
        return self.papers[name]


def read_palette(source: str) -> dict[str, str]:
    found = dict(re.findall(r"\bstatic const (\w+) = Color\(0x([0-9A-F]{8})\);", source))
    if not found:
        raise ValueError("the palette has no colours as it used to")
    return found


def read(palette_source: str | None = None, roles_source: str | None = None) -> Tokens:
    """The colours of the app, or those of the given sources."""
    palette = read_palette(PALETTE.read_text() if palette_source is None else palette_source)
    source = ROLES.read_text() if roles_source is None else roles_source

    def tone(name: str) -> str:
        if name not in palette:
            raise ValueError(f"colors.dart names {name}, which the palette does not have")
        return palette[name]

    papers = {}
    for name, block in re.findall(r"\bstatic const (\w+) = AppColors\((.*?)\);", source, re.DOTALL):
        opacity = re.search(r"\bmarkerOpacity: ([\d.]+)", block)
        roles = {role: tone(value) for role, value in re.findall(r"\b(\w+): Palette\.(\w+)", block)}
        if not roles or opacity is None or re.search(r"\bColor\(", block):
            raise ValueError(f"the {name} paper in colors.dart does not look as it used to")
        papers[name] = Paper(roles, float(opacity[1]))
    pens = re.search(r"\benum MarkerColor \{(.*?);", source, re.DOTALL)
    markers = {name: tone(value) for name, value in re.findall(r"\b(\w+)\(Palette\.(\w+)\)", pens[1] if pens else "")}
    if not papers or not markers:
        raise ValueError("colors.dart has no papers or no highlighters as it used to")
    return Tokens(palette, papers, markers)


def hex_color(argb: str) -> str:
    """#RRGGBB of a colour that hides what is under it."""
    if not argb.startswith("FF"):
        raise ValueError(f"{argb} lets through what is under it")
    return f"#{argb[2:]}"


def css_color(argb: str, opacity: float = 1) -> str:
    alpha, red, green, blue = (int(argb[start : start + 2], 16) for start in range(0, 8, 2))
    strength = round(alpha / 255 * opacity, 2)
    return f"#{argb[2:].lower()}" if strength == 1 else f"rgb({red} {green} {blue} / {strength:g})"


def main() -> int:
    tokens = read()
    for name, argb in tokens.palette.items():
        print(f"{name:20} {css_color(argb)}")
    for name, paper in tokens.papers.items():
        print(f"\n{name} (highlighter {paper.marker_opacity:g})")
        for role, argb in paper.roles.items():
            print(f"  {role:18} {css_color(argb)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
