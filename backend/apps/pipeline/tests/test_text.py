import unicodedata

import pytest

from apps.pipeline.language.text import normalize_text


def test_curly_marks_become_plain():
    assert normalize_text("“I don’t,” he says…") == '"I don\'t," he says...'


def test_whitespace_is_collapsed():
    assert normalize_text("  Deniz\t is   here.\n") == "Deniz is here."


def test_text_is_stored_in_nfc():
    decomposed = unicodedata.normalize("NFD", "Ümit")
    assert len(decomposed) == 5
    assert normalize_text(decomposed) == "Ümit"


def test_characters_outside_the_bmp_are_rejected():
    with pytest.raises(ValueError, match="outside the Basic Multilingual Plane"):
        normalize_text("Nice bus \U0001f68c")
