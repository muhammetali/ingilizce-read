"""What the panel shares with the app. Its review page is not generated: this ties it to the source."""

import re
from pathlib import Path

import design_tokens
from design_tokens import css_color

REVIEW_CSS = Path(__file__).resolve().parents[2] / "backend/apps/review/static/review/review.css"
PAPER, MARKER = "white", "yellow"


def test_the_review_page_marks_words_with_the_highlighter_of_the_app():
    tokens = design_tokens.read()
    paper = tokens.paper(PAPER)
    found = dict(re.findall(r"--review-(marker(?:-text)?): ([^;]+);", REVIEW_CSS.read_text()))
    assert found == {
        "marker": css_color(tokens.markers[MARKER], paper.marker_opacity),
        "marker-text": css_color(paper.roles["onMarker"]),
    }
