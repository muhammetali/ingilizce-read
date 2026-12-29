"""Word boundaries. This module is the only place that decides where a word starts and ends.

Annotation, audio timings and tap handling all refer to the indexes produced here.
"""

from dataclasses import dataclass

from .rules import rules_of


@dataclass(frozen=True)
class TokenSpan:
    index: int
    start: int  # inclusive, in Unicode code points
    end: int  # exclusive
    text: str


def tokenize(text: str, language_code: str) -> list[TokenSpan]:
    return [
        TokenSpan(index, match.start(), match.end(), match.group())
        for index, match in enumerate(rules_of(language_code).word.finditer(text))
    ]
