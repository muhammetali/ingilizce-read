"""Cut the fonts of the app to what the site needs: the letters of Turkish and English, and the weights in use.

Everything written here is generated: run site_fonts.sh again when a font of the app changes.
"""

from pathlib import Path

from fontTools.subset import Options, Subsetter
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

ROOT = Path(__file__).resolve().parents[2]
FONTS = ROOT / "packages/design_system/assets/fonts"
SITE = ROOT / "site/brand"

LETTERS = [*range(0x20, 0x7F), *range(0xA0, 0xAD), *range(0xAE, 0x100), *map(ord, "ĞğİıŞş–—‘’“”…•")]
WEIGHTS = (400, 600)
# Literata is drawn anew for every size; the site shows it in one, that of a line to read.
SIZES = {"Literata": 24}


def main() -> None:
    for name in ("Literata", "Figtree"):
        font = TTFont(FONTS / f"{name}.ttf")
        options = Options()
        options.layout_features = ["kern", "liga", "calt", "ccmp", "locl", "mark", "mkmk"]
        subsetter = Subsetter(options)
        subsetter.populate(unicodes=LETTERS)
        subsetter.subset(font)
        missing = [chr(letter) for letter in LETTERS if letter not in font.getBestCmap()]
        if missing:
            raise SystemExit(f"{name} has no {' '.join(missing)}")
        font = instantiateVariableFont(font, {"wght": WEIGHTS} | ({"opsz": SIZES[name]} if name in SIZES else {}))
        font.flavor = "woff2"
        path = SITE / f"{name.lower()}.woff2"
        font.save(path)
        print(f"{path.relative_to(ROOT)}: {path.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
