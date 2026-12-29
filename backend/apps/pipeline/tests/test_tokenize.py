import pytest

from apps.pipeline.language.tokenize import tokenize


@pytest.mark.parametrize(
    ("text", "words"),
    [
        ("Deniz gets on the bus.", ["Deniz", "gets", "on", "the", "bus"]),
        ('"I don\'t know," says Tom.', ["I", "don't", "know", "says", "Tom"]),
        ("It is 8:30 now.", ["It", "is", "8:30", "now"]),
        ("Mrs. Clark's cat is well-known.", ["Mrs", "Clark's", "cat", "is", "well-known"]),
        ("Oh no! The bus!", ["Oh", "no", "The", "bus"]),
        ("It costs 2.5 or 1,000.", ["It", "costs", "2.5", "or", "1,000"]),
        ("The 3rd bus, at five o'clock.", ["The", "3rd", "bus", "at", "five", "o'clock"]),
        ("The boys' room - here.", ["The", "boys", "room", "here"]),
        ("Ümit's café is open.", ["Ümit's", "café", "is", "open"]),
    ],
)
def test_words(text, words):
    tokens = tokenize(text, "en")
    assert [token.text for token in tokens] == words
    assert [token.index for token in tokens] == list(range(len(words)))
    for token in tokens:
        assert text[token.start : token.end] == token.text


def test_unknown_language_is_an_error():
    with pytest.raises(ValueError, match="no word and sentence rules"):
        tokenize("Merhaba", "xx")
