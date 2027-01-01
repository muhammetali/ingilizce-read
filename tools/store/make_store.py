"""Usage: python -m store.make_store SCREENS SHAPE OUT

Puts the pictures for the shops together, inside the container of the browser tests: the words and the order from
pictures.py, the drawings from art/, the screens that `make store-screens` took in the folder SCREENS, and the fonts and
the colours of the app. SHAPE is one of SHAPES. Writes OUT/<number>-<name>.png, and for Google Play the banner and
the icon too. `make store-pictures` calls it.
"""

import html
import struct
import sys
from pathlib import Path
from typing import NamedTuple

import design_tokens
from store.pictures import BANNER, PICTURES

ART = Path(__file__).parent / "art"
DESIGN = design_tokens.DESIGN
NAVY = "blue900"  # the name that the palette has for the colour of the sign of the app
# The frame of a screen that stands on that navy, a little lighter so that it is seen. Only these pictures have it.
FRAME_ON_NAVY = "#2b3c77"  # ssot-ok: the-pictures-for-the-shops-alone-have-this-tone


class Shape(NamedTuple):
    width: int
    height: int
    most: int  # how many pictures the shop takes
    bar: float  # how much of the height of a screen the clock and the battery take
    part: float = 1  # how much of the width of a screen is shown, unless it is a whole one: see pictures.py


SHAPES = {
    "play": Shape(1080, 1920, 8, 0.065),
    "iphone": Shape(1320, 2868, 10, 0.065),
    "ipad": Shape(2064, 2752, 10, 0.02, 0.68),
}
BANNER_SIZE = (1024, 500)
ICON_SIZE = (512, 512)


def colors() -> dict[str, str]:
    """The highlighters and the pen of the app, by their names there, and the navy of its sign."""
    tokens = design_tokens.read()
    white, night = tokens.paper("white").roles, tokens.paper("night").roles
    tones = tokens.markers | {
        "pen": white["pen"],
        "paper": white["paper"],
        "sheet": white["paperRaised"],
        "night": night["paper"],
        "navy": tokens.palette[NAVY],
    }
    tones = {name: design_tokens.hex_color(argb) for name, argb in tones.items()}
    if tones["navy"].lower() not in (DESIGN / "brand/icon.svg").read_text().lower():
        raise ValueError("the sign of the app has another navy")
    return tones


STYLE = """
@font-face { font-family: Figtree; src: url(file://%(fonts)s/Figtree.ttf); font-weight: 300 900; }
* { box-sizing: border-box; margin: 0; }
html, body { width: 100%%; height: 100%%; overflow: hidden; }
body { --u: calc(100vw / var(--units)); background: var(--ground); color: var(--words); font-family: Figtree;
  position: relative; -webkit-font-smoothing: antialiased; }
h1 { font-weight: 800; letter-spacing: -0.022em; line-height: 1.13; font-size: calc(var(--size) * var(--u)); }
h1 span { display: block; white-space: nowrap; }
mark { position: relative; margin: 0 0.1em; background: none; color: %(navy)s; z-index: 0; }
/* The stroke of the highlighter: slanted at both ends, like the one in the sign of the app. */
mark::before { content: ""; position: absolute; z-index: -1; inset: 0.09em -0.13em 0.02em; background: var(--stroke);
  transform: skewX(-9deg); border-radius: 0.05em; }
.badge { position: absolute; background: #fff; color: %(navy)s; font-weight: 700; transform: rotate(-3deg);
  border-radius: calc(20 * var(--u)); padding: calc(16 * var(--u)) calc(34 * var(--u)); white-space: nowrap; }
.screen { position: absolute; overflow: hidden; background: var(--paper); border-style: solid;
  border-color: var(--frame); border-width: calc(12 * var(--u)) calc(12 * var(--u)) 0;
  border-radius: calc(58 * var(--u)) calc(58 * var(--u)) 0 0;
  box-shadow: 0 calc(18 * var(--u)) calc(70 * var(--u)) rgb(%(navy_parts)s / 0.26); }
.screen img { position: absolute; }
/* Under a large drawing the screen fades into its paper, and under one in the dark its words do. */
.rest { position: absolute; left: 0; right: 0; bottom: 0; background: var(--paper); }
.dark { position: absolute; background: radial-gradient(closest-side, var(--paper) 70%%, transparent); }
.sign svg { display: block; width: 100%%; height: auto; }
.art { position: absolute; filter: drop-shadow(0 calc(16 * var(--u)) calc(26 * var(--u)) rgb(%(navy_parts)s / 0.24)); }
"""


def ground_of(picture: dict, tones: dict[str, str]) -> str:
    """The colours of a picture as variables of the style sheet. On the yellow highlighter the stroke is white."""
    ground = picture["ground"]
    is_dark = ground in ("pen", "navy")
    values = {
        "ground": tones[ground],
        "words": "#ffffff" if is_dark else tones["navy"],
        "stroke": "#ffffff" if ground == "yellow" else tones["yellow"],
        "frame": "#ffffff" if ground == "pen" else FRAME_ON_NAVY if ground == "navy" else tones["navy"],
        "paper": tones[{"night": "night", "settings": "sheet"}.get(picture.get("screen"), "paper")],
    }
    return "".join(f"--{name}:{value};" for name, value in values.items())


def title_of(picture: dict) -> str:
    lines = [html.escape(line) for line in picture["title"]]
    mark = html.escape(picture["mark"])
    if sum(line.count(mark) for line in lines) != 1:
        raise ValueError(f"{mark!r} has to be in the title once: {lines}")
    return "<h1>" + "".join(f"<span>{line.replace(mark, f'<mark>{mark}</mark>')}</span>" for line in lines) + "</h1>"


def at(**places: float) -> str:
    return "".join(f"{name}:calc({value} * var(--u));" for name, value in places.items())


def page_of(picture: dict, number: int, shape: Shape, tones: dict[str, str], screens: Path) -> str:
    """One picture. All lengths are in units of which the width has 1080; a tablet is wider, so it has more of them."""
    is_tablet = shape.part < 1
    part = 1 if picture.get("whole") else shape.part
    units = 1500 if is_tablet else 1080
    height = units * shape.height / shape.width
    middle = units / 2
    screen_file = screens / f"{picture['screen']}.png"
    wide, tall = size_of(screen_file)
    layout = picture.get("layout", "corner")
    left = number % 2 == 0

    size = 132 if layout == "hero" else 112
    title_top = 0.05 * height
    top = title_top + len(picture["title"]) * size * 1.13
    screen_width = (0.86 if picture.get("whole") else 0.76) * units if is_tablet else 0.84 * units
    shown_width = (screen_width - 24) / part
    shown_height = shown_width * tall / wide
    begin = max(shape.bar, picture.get("begin", (0, 0))[is_tablet])
    badge = rest = ""
    if layout == "hero":
        badge = (
            f'<div class="badge" style="{at(top=top + 26, left=middle - 205)}font-size:calc(46 * var(--u))">'
            f"{html.escape(picture['badge'])}</div>"
        )
        art_size = min(units * 0.98, height * 0.5)
        place = at(top=top + 60, left=middle - art_size / 2, width=art_size)
        top += 60 + art_size * 0.86
    else:
        top += 0.042 * height
        side = "left" if left else "right"
        if layout == "large":
            # As large as fits under the words of the screen, and a little over the lower edge.
            words_end = top + (picture["words_end"][is_tablet] - begin) * shown_height
            art_size = min(height - words_end + 0.02 * height, 0.86 * units)
            place = at(top=words_end, left=middle - art_size / 2, width=art_size)
            rest = f'<div class="rest" style="{at(top=words_end - top)}"></div>'
        elif layout == "top":
            # Over the page that lies in the dark behind a sheet.
            art_size = 0.42 * units
            place = at(top=top - 0.13 * art_size, width=art_size, **{side: -10})
        else:
            art_size = 0.47 * units
            edge = middle - screen_width / 2 + 12
            place = at(bottom=-24, width=art_size, **{side: -40})
            if picture["screen"] == "night":
                # Of the size of the drawing and a little more, around the same middle.
                size_of_dark, over = art_size * 1.2, art_size * 0.1
                behind = at(bottom=-24 - over, width=size_of_dark, height=size_of_dark, **{side: -40 - over - edge})
                rest = f'<div class="dark" style="{behind}"></div>'
    shown = at(top=-begin * shown_height, left=-(1 - part) / 2 * shown_width, width=shown_width)
    return (
        f'<body style="{ground_of(picture, tones)}--units:{units};--size:{size}">'
        f'<div class="screen" style="{at(left=middle - screen_width / 2, top=top, width=screen_width, bottom=0)}">'
        f'<img src="file://{screen_file}" style="{shown}">{rest}</div>'
        f'<div style="position:absolute;left:0;right:0;text-align:center;{at(top=title_top)}">{title_of(picture)}</div>'
        f"{badge}"
        f'<img class="art" src="file://{ART}/{picture["art"]}.webp" style="{place}">'
        "</body>"
    )


def banner_of(tones: dict[str, str]) -> str:
    """The wide picture above the page in Google Play, which may cut its edges off."""
    sign = (DESIGN / "brand/wordmark_night.svg").read_text()
    values = ground_of({"ground": "navy"}, tones)
    return (
        f'<body style="{values}--units:1024;--size:74">'
        f'<div class="sign" style="position:absolute;{at(left=72, top=58, width=196)}">{sign}</div>'
        f'<div style="position:absolute;{at(left=82, top=160)}">{title_of(BANNER)}</div>'
        f'<div class="badge" style="{at(left=78, top=368)}font-size:calc(30 * var(--u))">'
        f"{html.escape(BANNER['badge'])}</div>"
        f'<img class="art" src="file://{ART}/{BANNER["art"]}.webp" style="{at(right=34, top=-6, width=512)}">'
        "</body>"
    )


def size_of(png: Path) -> tuple[int, int]:
    return struct.unpack(">II", png.read_bytes()[16:24])


def take(page, body: str, style: str, size: tuple[int, int], target: Path) -> None:
    """Draws the page and saves it without an alpha channel, which the shops do not take."""
    page.set_viewport_size({"width": size[0], "height": size[1]})
    source = target.with_suffix(".html")
    source.write_text(f"<!doctype html><meta charset=utf-8><style>{style}</style>{body}")
    page.goto(f"file://{source}")
    page.evaluate("document.fonts.ready")
    broken = page.evaluate("[...document.images].filter((image) => !image.naturalWidth).map((image) => image.src)")
    outside = page.evaluate(
        "[...document.querySelectorAll('h1 span, .badge')].filter((part) => { const box = document.createRange();"
        "box.selectNodeContents(part); const { left, right } = box.getBoundingClientRect();"
        "return left < innerWidth * 0.03 || right > innerWidth * 0.97; }).map((part) => part.textContent)"
    )
    if broken or outside:
        raise ValueError(f"{target.name}: missing {broken}, too wide {outside}")
    page.screenshot(path=target)
    source.unlink()
    data = target.read_bytes()
    # Colour type 2: red, green and blue only.
    if size_of(target) != size or data[25] != 2 or len(data) > 8_000_000:
        raise ValueError(f"{target.name} is not as the shops want it")


def main(screens: Path, shape: str, out: Path) -> None:
    # Only the container of the browser tests has it; the tests of the words and of the sizes do without.
    from playwright.sync_api import sync_playwright

    wanted = SHAPES[shape]
    tones = colors()
    navy = tones["navy"]
    parts = " ".join(str(int(navy[start : start + 2], 16)) for start in (1, 3, 5))
    style = STYLE % {"fonts": DESIGN / "assets/fonts", "navy": navy, "navy_parts": parts}
    out.mkdir(parents=True, exist_ok=True)
    with sync_playwright() as driver:
        browser = driver.chromium.launch()
        page = browser.new_page()
        for number, picture in enumerate(PICTURES[: wanted.most], 1):
            body = page_of(picture, number, wanted, tones, screens)
            take(page, body, style, wanted[:2], out / f"{number}-{picture['name']}.png")
        if shape == "play":
            take(page, banner_of(tones), style, BANNER_SIZE, out / "banner.png")
            icon = f'<body><img src="file://{DESIGN}/brand/icon.svg" style="display:block;width:100vw"></body>'
            take(page, icon, style, ICON_SIZE, out / "icon.png")
        browser.close()


if __name__ == "__main__":
    main(Path(sys.argv[1]), sys.argv[2], Path(sys.argv[3]))
