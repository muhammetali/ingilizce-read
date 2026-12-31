"""Usage: python tools/site_brand.py [--check]

Writes what the site shares with the app into site/brand/: the colours of the papers and of the highlighter, the name,
the sign and the licences of the fonts. Their only source is packages/design_system. With --check it only says whether
the site still has them. The fonts come from tools/brand/site_fonts.sh.
"""

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DESIGN = ROOT / "packages/design_system"
SITE = ROOT / "site/brand"

# The app follows the phone between these two papers, and so does the site.
LIGHT, DARK = "white", "night"
MARKER = "yellow"
COPIES = (
    "brand/wordmark.svg",
    "brand/wordmark_night.svg",
    "brand/icon.svg",
    "assets/fonts/OFL-Literata.txt",
    "assets/fonts/OFL-Figtree.txt",
)


def css_color(argb: str, opacity: float = 1) -> str:
    alpha, red, green, blue = (int(argb[start : start + 2], 16) for start in range(0, 8, 2))
    strength = round(alpha / 255 * opacity, 2)
    return f"#{argb[2:].lower()}" if strength == 1 else f"rgb({red} {green} {blue} / {strength:g})"


def paper(source: str, name: str) -> dict[str, str]:
    """The colours of one paper, by the names they have in the app, and the highlighter as it looks on it."""
    block = re.search(rf"static const {name} = AppColors\((.*?)\);", source, re.DOTALL)
    marker = re.search(rf"\b{MARKER}\(Color\(0x([0-9A-F]{{8}})\)\)", source)
    if block is None or marker is None:
        raise ValueError(f"colors.dart has no {name} paper or no {MARKER} marker as it used to")
    colors = {
        re.sub(r"[A-Z]", lambda letter: f"-{letter[0].lower()}", field): css_color(value)
        for field, value in re.findall(r"\b(\w+): Color\(0x([0-9A-F]{8})\)", block[1])
    }
    opacity = re.search(r"\bmarkerOpacity: ([\d.]+)", block[1])
    if not colors or opacity is None:
        raise ValueError(f"the {name} paper in colors.dart does not look as it used to")
    return colors | {"marker": css_color(marker[1], float(opacity[1]))}


def stylesheet(source: str) -> str:
    def rules(name: str, indent: str) -> str:
        return "\n".join(f"{indent}--{field}: {value};" for field, value in paper(source, name).items())

    return (
        "/* Written by tools/site_brand.py from packages/design_system/lib/src/colors.dart. */\n"
        f":root {{\n  color-scheme: light dark;\n{rules(LIGHT, '  ')}\n}}\n\n"
        f"@media (prefers-color-scheme: dark) {{\n  :root {{\n{rules(DARK, '    ')}\n  }}\n}}\n"
    )


def files() -> dict[str, str]:
    colors = stylesheet((DESIGN / "lib/src/colors.dart").read_text())
    return {"colors.css": colors} | {Path(path).name: (DESIGN / path).read_text() for path in COPIES}


def main(arguments: list[str]) -> int:
    wanted = files()
    if arguments == ["--check"]:
        stale = [
            name for name, text in wanted.items() if not (SITE / name).is_file() or (SITE / name).read_text() != text
        ]
        for name in stale:
            print(f"site/brand/{name} is not what the app has. Run 'make gen'.")
        return 1 if stale else 0
    if arguments:
        print(__doc__, file=sys.stderr)
        return 2
    SITE.mkdir(parents=True, exist_ok=True)
    for name, text in wanted.items():
        (SITE / name).write_text(text)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
