"""Split a normalized paragraph into reading units (one breath, one translation line).

Joining the result with single spaces always gives back the paragraph.
"""

import re

from pipeline.tokenize import tokenize

MIN_SENTENCE_WORDS = 3

_TERMINATOR = re.compile(r"[.!?]+[\"']?(?=\s|$)")

_ABBREVIATIONS = {"en": {"Mr", "Mrs", "Ms", "Dr"}}

# A quote followed by "... Mia asks." stays one unit even though "Mia" is capitalized.
_REPORTING_VERBS = {
    "en": {
        "says", "said", "asks", "asked", "shouts", "shouted", "answers", "answered",
        "replies", "replied", "whispers", "whispered", "cries", "cried", "calls",
        "called", "thinks", "thought", "adds", "added", "yells", "yelled",
    }
}
_REPORTING_WINDOW = 3


def split_sentences(paragraph: str, language_code: str, max_sentence_words: int) -> list[str]:
    pieces = _cut(paragraph, language_code)
    return _merge_short(pieces, language_code, max_sentence_words)


def _cut(paragraph: str, language_code: str) -> list[str]:
    pieces, start = [], 0
    for match in _TERMINATOR.finditer(paragraph):
        if _ends_abbreviation(paragraph, match, language_code):
            continue
        rest = paragraph[match.end() :].lstrip()
        if rest and (rest[0].islower() or _reports_quote(match.group(), rest, language_code)):
            continue
        pieces.append(paragraph[start : match.end()].strip())
        start = match.end()
    tail = paragraph[start:].strip()
    if tail:
        pieces.append(tail)
    return pieces


def _ends_abbreviation(paragraph: str, match: re.Match, language_code: str) -> bool:
    if not match.group().startswith("."):
        return False
    word = re.search(r"\w+$", paragraph[: match.start()])
    return bool(word) and word.group() in _ABBREVIATIONS.get(language_code, set())


def _reports_quote(terminator: str, rest: str, language_code: str) -> bool:
    if not terminator.endswith(('"', "'")):
        return False
    opening_words = re.findall(r"[^\W_]+", rest)[:_REPORTING_WINDOW]
    verbs = _REPORTING_VERBS.get(language_code, set())
    return any(word.lower() in verbs for word in opening_words)


def _word_count(text: str, language_code: str) -> int:
    return len(tokenize(text, language_code))


def _merge_short(pieces: list[str], language_code: str, max_words: int) -> list[str]:
    """Merge units shorter than MIN_SENTENCE_WORDS with a neighbour, if the result still fits."""
    merged = list(pieces)
    index = 0
    while index < len(merged):
        words = _word_count(merged[index], language_code)
        if words >= MIN_SENTENCE_WORDS:
            index += 1
            continue
        if index + 1 < len(merged):
            if words + _word_count(merged[index + 1], language_code) <= max_words:
                merged[index : index + 2] = [f"{merged[index]} {merged[index + 1]}"]
                continue
        elif index > 0 and words + _word_count(merged[index - 1], language_code) <= max_words:
            merged[index - 1 : index + 1] = [f"{merged[index - 1]} {merged[index]}"]
            continue
        index += 1
    return merged
