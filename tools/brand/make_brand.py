"""Render the brand images from the drawings in design_system/brand.

Sources: icon.svg, icon-mark.svg, the Literata font and the colours of the
design system, which tools/design_tokens.py reads. Writes the master PNGs that
flutter_launcher_icons and flutter_native_splash turn into platform files, the
wordmark the app shows, and the icon that Android puts on a notification of
the app given as the argument.
Everything written here is generated: change a source and run make.sh again.
"""

import io
import re
import subprocess
import sys
from pathlib import Path

import uharfbuzz as hb
from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
# The reader of the colours lies beside this folder.
sys.path.insert(0, str(ROOT / "tools"))
import design_tokens  # noqa: E402

DESIGN = ROOT / "packages/design_system"
BRAND = DESIGN / "brand"
MASTERS = BRAND / "png"
FLUTTER_ASSETS = DESIGN / "assets/brand"

HEADER_WIDTH = 120  # logical pixels of the wordmark inside the app
SPLASH_WIDTH = 180  # logical pixels of the wordmark on the launch screen
NOTIFICATION_SIZE = 24  # logical pixels; Android takes only the shape and colours it itself
NOTIFICATION_MARGIN = 1  # logical pixels that Android wants empty on every side
DENSITIES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}
SPLASH_MARK_SHARE = 0.78  # Android 12 cuts its launch image to a circle; this keeps the letter off the edge


def theme_color(theme: str, field: str) -> str:
    return design_tokens.hex_color(design_tokens.read().paper(theme).roles[field])


def render(svg: str, width: int, height: int | None = None) -> Image.Image:
    command = ["rsvg-convert", "-w", str(width), "-h", str(height or width)]
    png = subprocess.run(command, input=svg.encode(), capture_output=True, check=True).stdout
    return Image.open(io.BytesIO(png))


def on_wider_canvas(image: Image.Image, size: int) -> Image.Image:
    canvas = Image.new("RGBA", (size, size))
    canvas.paste(image, ((size - image.width) // 2, (size - image.height) // 2))
    return canvas


def without_margins(image: Image.Image) -> Image.Image:
    drawn = image.crop(image.getbbox())
    return on_wider_canvas(drawn, max(drawn.size))


def save(image: Image.Image, path: Path, *, opaque: bool = False) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    image.convert("RGB" if opaque else "RGBA").save(path)


def write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)


def wordmark(ink: str, stroke: str) -> tuple[str, float]:
    """The name as outlines with a highlighter stroke under "line"; returns SVG and height / width."""
    font = instantiateVariableFont(TTFont(DESIGN / "assets/fonts/Literata.ttf"), {"wght": 600, "opsz": 48})
    data = io.BytesIO()
    font.save(data)
    shaper = hb.Font(hb.Face(data.getvalue()))
    buffer = hb.Buffer()
    buffer.add_str("Litline")
    buffer.guess_segment_properties()
    hb.shape(shaper, buffer, {"kern": True, "liga": False})

    glyphs, order = font.getGlyphSet(), font.getGlyphOrder()
    paths, starts, x, top = [], [], 0, 0
    for info, position in zip(buffer.glyph_infos, buffer.glyph_positions, strict=True):
        name = order[info.codepoint]
        pen = SVGPathPen(glyphs)
        glyphs[name].draw(TransformPen(pen, (1, 0, 0, -1, x + position.x_offset, -position.y_offset)))
        paths.append(pen.getCommands())
        bounds = BoundsPen(glyphs)
        glyphs[name].draw(bounds)
        top = max(top, bounds.bounds[3])
        starts.append(x)
        x += position.x_advance

    # Same proportions as the stroke in the icon.
    cap = font["OS/2"].sCapHeight
    gap, height = 0.09 * cap, 0.14 * cap
    slant, begin = 0.25 * height, starts[3]
    marker = f"M{begin + slant:.1f} {gap:.1f}H{x + slant:.1f}L{x:.1f} {gap + height:.1f}H{begin:.1f}Z"
    pad = 0.04 * cap
    view_width, view_height = x + slant + 2 * pad, top + gap + height + 2 * pad
    body = "".join(f'<path d="{d}" fill="{ink}"/>' for d in paths)
    svg = (
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{-pad:.1f} {-top - pad:.1f} '
        f'{view_width:.1f} {view_height:.1f}" width="{view_width:.0f}" height="{view_height:.0f}">'
        f'<path d="{marker}" fill="{stroke}"/>{body}</svg>\n'
    )
    return svg, view_height / view_width


def main(app: Path) -> None:
    icon = (BRAND / "icon.svg").read_text()
    mark = (BRAND / "icon-mark.svg").read_text()
    navy = re.search(r'<rect[^>]*fill="(#[0-9A-Fa-f]{6})"', icon).group(1)
    yellow = re.search(r'<path fill="(#[0-9A-Fa-f]{6})"', mark).group(1)

    save(render(icon, 1024), MASTERS / "icon.png", opaque=True)
    save(render(mark, 1024), MASTERS / "icon_mark.png")
    white = re.sub(r'fill="#[0-9A-Fa-f]{6}"', 'fill="#FFFFFF"', mark)
    monochrome = render(white, 1024)
    save(monochrome, MASTERS / "icon_monochrome.png")
    shape = without_margins(monochrome)
    for density, scale in DENSITIES.items():
        size, inner = (round(side * scale) for side in (NOTIFICATION_SIZE, NOTIFICATION_SIZE - 2 * NOTIFICATION_MARGIN))
        small = on_wider_canvas(shape.resize((inner, inner), Image.Resampling.LANCZOS), size)
        save(small, app / f"android/app/src/main/res/drawable-{density}/ic_notification.png")
    save(on_wider_canvas(render(mark, round(960 * SPLASH_MARK_SHARE)), 960), MASTERS / "splash_android12.png")

    for suffix, ink in (("", navy), ("_night", theme_color("night", "ink"))):
        svg, ratio = wordmark(ink, yellow)
        write(BRAND / f"wordmark{suffix}.svg", svg)
        # The splash package expects an image drawn for 4x screens.
        width = SPLASH_WIDTH * 4
        save(render(svg, width, round(width * ratio)), MASTERS / f"splash{suffix}.png")
        for scale in (1, 2, 3):
            folder = FLUTTER_ASSETS if scale == 1 else FLUTTER_ASSETS / f"{scale}.0x"
            width = HEADER_WIDTH * scale
            save(render(svg, width, round(width * ratio)), folder / f"wordmark{suffix}.png")
    print("brand images written")


if __name__ == "__main__":
    main(ROOT / sys.argv[1])
