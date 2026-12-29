"""Canonical form of story text. Character offsets are computed on this form only."""

import re
import unicodedata

_PLAIN_MARKS = str.maketrans(
    {
        "‘": "'",
        "’": "'",
        "‛": "'",
        "′": "'",
        "“": '"',
        "”": '"',
        "„": '"',
        "…": "...",
    }
)


def normalize_text(text: str) -> str:
    """NFC, plain quotes and apostrophes, single spaces, no characters outside the BMP.

    Staying inside the Basic Multilingual Plane keeps Python (code point) offsets
    equal to Dart (UTF-16 unit) offsets.
    """
    text = unicodedata.normalize("NFC", text).translate(_PLAIN_MARKS)
    text = re.sub(r"\s+", " ", text).strip()
    outside = [char for char in text if ord(char) > 0xFFFF]
    if outside:
        raise ValueError(f"characters outside the Basic Multilingual Plane: {outside!r}")
    return text
