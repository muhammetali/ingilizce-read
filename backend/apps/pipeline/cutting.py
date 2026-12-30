"""From the text of sentences to their words: where a word ends is decided here and not by a model."""

from collections.abc import Sequence
from typing import NamedTuple

from apps.content.models import Token
from apps.curriculum.models import Language

from .language.speech import respell
from .language.tokenize import TokenSpan, tokenize
from .language.words import WordForm, word_forms
from .lexemes import lexeme_of
from .providers.base import ParsedToken, Parser


class CutSentence(NamedTuple):
    text: str
    tokens: list[Token]
    """Not saved yet."""
    parsed: list[ParsedToken]


def cut_words(texts: Sequence[str], language: Language, parser: Parser) -> list[CutSentence]:
    """The words of every sentence with their base forms, dictionary words and the way they are spoken."""
    code = language.code
    spans = [tokenize(text, code) for text in texts]
    if not all(spans) or not texts:
        raise ValueError("There is no text, or a sentence without a word.")
    parsed = parser.parse(texts, code)
    forms = word_forms(list(zip(spans, parsed, strict=True)), code)
    return [
        CutSentence(
            text,
            [_token(*word, language) for word in zip(words, their_forms, _spoken(words, pieces, code), strict=True)],
            pieces,
        )
        for text, words, their_forms, pieces in zip(texts, spans, forms, parsed, strict=True)
    ]


def _spoken(spans: Sequence[TokenSpan], parsed: Sequence[ParsedToken], language_code: str) -> list[str]:
    tags = {piece.start: piece.tag for piece in parsed}
    return respell([span.text for span in spans], [tags.get(span.start, "") for span in spans], language_code)


def _token(span: TokenSpan, form: WordForm, spoken_as: str, language: Language) -> Token:
    return Token(
        text=span.text,
        start=span.start,
        end=span.end,
        lemma=form.lemma,
        pos=form.pos,
        is_contraction=form.is_contraction,
        spoken_as=spoken_as,
        lexeme=lexeme_of(form, language),
    )
