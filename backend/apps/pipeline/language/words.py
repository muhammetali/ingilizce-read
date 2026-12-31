"""The base form and part of speech of our words.

The parser only informs: where a word starts and ends is decided in `tokenize`. A word takes the values of the first
piece of the parser that overlaps it; a word with a hyphen is put together again.
"""

from collections.abc import Sequence
from typing import NamedTuple

from apps.curriculum.models import PartOfSpeech
from apps.pipeline.providers.base import ParsedToken

from .rules import rules_of
from .tokenize import TokenSpan

_OWNER_ENDING = "POS"
"""The tag of the 's in "Tom's bus"."""
_NAMING = {PartOfSpeech.PROPN, PartOfSpeech.NOUN, PartOfSpeech.ADJ}
"""What a capital word can be: "May" is a month, but not in "May I come in?"."""
_BEFORE_NOUN = "amod"
"""How "known" hangs on "city" in "a well-known city"."""


class WordForm(NamedTuple):
    lemma: str
    pos: str
    is_contraction: bool


def word_forms(
    sentences: Sequence[tuple[Sequence[TokenSpan], Sequence[ParsedToken]]], language_code: str
) -> list[list[WordForm]]:
    """The forms of all words of a story. It takes the whole story, because a name may be recognized elsewhere in it."""
    capitals = rules_of(language_code).capital_words
    described = [[_described(span, parsed, capitals) for span in spans] for spans, parsed in sentences]
    names = _names([word for sentence in described for word in sentence])
    return [
        [WordForm(stem, PartOfSpeech.PROPN, is_contraction=False) if stem in names else form for stem, form in sentence]
        for sentence in described
    ]


def _described(span: TokenSpan, parsed: Sequence[ParsedToken], capitals: frozenset[str]) -> tuple[str, WordForm]:
    """The word as it is written, without the ending of an owner, and its form."""
    pieces = [piece for piece in parsed if piece.start < span.end and piece.end > span.start]
    if not pieces:
        raise ValueError(f"The parser has nothing for {span.text!r} at {span.start}-{span.end}.")
    stem = span.text
    if len(pieces) > 1 and pieces[-1].tag == _OWNER_ENDING:
        stem = stem[: pieces.pop().start - span.start]
    first, last = pieces[0], pieces[-1]
    if "-" in stem and first is not last:
        return stem, _compound(stem, last, last.start - span.start)
    lemma, pos = first.lemma.rstrip("."), first.pos
    if stem in capitals and pos in _NAMING:
        lemma = stem
    if lemma in capitals:
        # Tagged as a name, but a word to learn.
        pos = PartOfSpeech.NOUN if pos == PartOfSpeech.PROPN else pos
    elif pos != PartOfSpeech.PROPN:
        lemma = lemma.lower()
    return stem, WordForm(lemma, pos, is_contraction="'" in stem and first is not last)


def _compound(stem: str, last: ParsedToken, last_start: int) -> WordForm:
    """ "T-shirts" is a dictionary word of its own; its last piece says what it is."""
    if last.dep == _BEFORE_NOUN:
        return WordForm(stem.lower(), PartOfSpeech.ADJ, is_contraction=False)
    lemma = stem[:last_start] + last.lemma
    if last.pos != PartOfSpeech.PROPN:
        lemma = lemma.lower()
    return WordForm(lemma, last.pos, is_contraction=False)


def _names(words: Sequence[tuple[str, WordForm]]) -> set[str]:
    """Words that are a name wherever they stand.

    A small model may take a name at the start of a sentence for a common noun. A capitalized word that it called a name
    somewhere, and that nobody wrote in lower case, is one everywhere.
    """
    lowercase = {text for text, _ in words if text.islower()}
    return {
        text
        for text, form in words
        if form.pos == PartOfSpeech.PROPN
        and not form.is_contraction
        and text[:1].isupper()
        and text.lower() not in lowercase
    }


def listed_form(headword: str, language_code: str) -> str:
    """A word of a list, written like the base forms above."""
    stem = headword.rstrip(".")
    return stem if stem in rules_of(language_code).capital_words else stem.lower()
