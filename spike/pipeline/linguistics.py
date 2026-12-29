"""Lemma and part of speech for our words.

spaCy only informs: word boundaries stay the ones from `pipeline.tokenize`.
Each of our words takes the values of the first spaCy token overlapping it.
"""

from collections.abc import Callable
from copy import deepcopy
from dataclasses import dataclass

MODEL_NAME = "en_core_web_sm"
PROPER_NOUN = "PROPN"
_KEEPS_CAPITAL = {"I"}


@dataclass(frozen=True)
class Parsed:
    start: int
    end: int
    lemma: str
    pos: str


Parser = Callable[[str], list[Parsed]]


def load_parser() -> Parser:
    import spacy  # imported here so other modules do not need it

    nlp = spacy.load(MODEL_NAME)

    def parse(text: str) -> list[Parsed]:
        return [Parsed(t.idx, t.idx + len(t.text), t.lemma_, t.pos_) for t in nlp(text)]

    return parse


def lemma_and_pos(start: int, end: int, parsed: list[Parsed]) -> tuple[str, str]:
    first = next((p for p in parsed if p.start < end and p.end > start), None)
    if first is None:
        raise ValueError(f"no parser token covers characters {start}-{end}")
    lemma = first.lemma.rstrip(".")
    if first.pos != PROPER_NOUN and lemma not in _KEEPS_CAPITAL:
        lemma = lemma.lower()
    return lemma, first.pos


def lexeme_key(lemma: str, pos: str) -> str | None:
    """Names and numbers written with digits are not vocabulary to review."""
    if pos == PROPER_NOUN or any(char.isdigit() for char in lemma):
        return None
    return f"{lemma}|{pos}"


def analyze(base: dict, parse: Parser) -> dict:
    """Return a copy of the base layer with lemma, pos and lexeme filled in."""
    result = deepcopy(base)
    words = []  # (sentence text, token, lemma, pos)
    for sentence in result["sentences"]:
        parsed = parse(sentence["text"])
        for token in sentence["tokens"]:
            words.append((sentence["text"], token, *lemma_and_pos(token["start"], token["end"], parsed)))
    names = _names(words)
    lexemes: dict[str, dict] = {}
    for text, token, lemma, pos in words:
        shown = text[token["start"] : token["end"]]
        if shown in names:
            lemma, pos = shown, PROPER_NOUN
        key = lexeme_key(lemma, pos)
        token.update(lemma=lemma, pos=pos, lexeme=key)
        if key:
            # the level comes from the word list, which arrives in a later phase
            lexemes[key] = {"lemma": lemma, "pos": pos, "level": None}
    result["lexemes"] = lexemes
    return result


def _names(words: list[tuple]) -> set[str]:
    """Capitalized words the parser called a name somewhere and nobody wrote in lowercase.

    The small model sometimes reads a name at the start of a sentence as a common noun.
    """
    shown = [(text[token["start"] : token["end"]], pos) for text, token, _, pos in words]
    lowercase = {word for word, _ in shown if word.islower()}
    return {
        word
        for word, pos in shown
        if pos == PROPER_NOUN and word[:1].isupper() and word.lower() not in lowercase
    }
