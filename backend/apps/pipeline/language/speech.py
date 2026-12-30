"""Text as it is given to a voice. The text that the learner sees never changes."""

import re
from collections.abc import Iterable, Sequence

from .rules import rules_of

# "8:30" is otherwise read with a pause at the colon.
_CLOCK_TIME = re.compile(r"\b(\d{1,2}):(\d{2})\b")


def respell(words: Sequence[str], tags: Sequence[str], language_code: str) -> list[str]:
    """For every word of a sentence how to write it for a voice, or "" when its spelling leaves no doubt."""
    known = rules_of(language_code).respellings
    lowered = [word.lower() for word in words]
    return [
        next(
            (
                entry.spoken_as
                for entry in known
                if entry.word == word and tag in entry.tags and (not entry.before or entry.before == following)
            ),
            "",
        )
        for word, tag, following in zip(lowered, tags, [*lowered[1:], ""], strict=True)
    ]


def speech_text(text: str, respelled: Iterable[tuple[int, int, str]], language_code: str) -> str:
    """`respelled` are the places in the text that are spoken as something else, in reading order."""
    parts, position = [], 0
    for start, end, spoken_as in respelled:
        parts += [text[position:start], spoken_as]
        position = end
    return speech_form("".join([*parts, text[position:]]), language_code)


def speech_form(text: str, language_code: str) -> str:
    """Without the full stop of a title, which makes a voice pause before the name, and with clock times in words."""
    titles = "|".join(sorted(rules_of(language_code).abbreviations))
    without_stops = re.sub(rf"\b({titles})\.(?=\s+\w)", r"\1", text)
    return _CLOCK_TIME.sub(_spoken_time, without_stops)


def _spoken_time(match: re.Match[str]) -> str:
    hour, minute = match.groups()
    if minute == "00":
        return f"{hour} o'clock"
    if minute.startswith("0"):
        return f"{hour} oh {minute[1]}"
    return f"{hour} {minute}"
