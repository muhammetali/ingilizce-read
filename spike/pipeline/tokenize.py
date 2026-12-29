"""Word boundaries. This module is the only place that decides where a word starts and ends.

Annotation, audio timings and tap handling all refer to the indexes produced here.
"""

import re
from dataclasses import dataclass


@dataclass(frozen=True)
class TokenSpan:
    index: int
    start: int  # inclusive, in Unicode code points
    end: int  # exclusive
    text: str


# A number with inner separators ("8:30", "2.5"), or a run of letters and digits
# that may be joined by apostrophes or hyphens ("don't", "well-known").
_ENGLISH_WORD = re.compile(r"\d+(?:[.,:]\d+)+|[^\W_]+(?:['\-][^\W_]+)*")

_WORD_PATTERNS = {"en": _ENGLISH_WORD}


def tokenize(text: str, language_code: str) -> list[TokenSpan]:
    try:
        pattern = _WORD_PATTERNS[language_code]
    except KeyError:
        raise ValueError(f"no tokenizer registered for language {language_code!r}") from None
    return [
        TokenSpan(index, match.start(), match.end(), match.group())
        for index, match in enumerate(pattern.finditer(text))
    ]
