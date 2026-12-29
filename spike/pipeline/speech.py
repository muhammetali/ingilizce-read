"""Text as it is sent to the speech engine. The text shown to the learner never changes."""

import re
from collections.abc import Callable

# The period after a title makes the engine pause between the title and the name.
_TITLE_PERIOD = {"en": re.compile(r"\b(Mr|Mrs|Ms|Dr)\.(?=\s+\w)")}
# "8:30" is otherwise read with a pause at the colon.
_CLOCK_TIME = re.compile(r"\b(\d{1,2}):(\d{2})\b")

# Spoken alone, these would be read as the name of a letter.
_WORD_PHONEMES = {"en": {"a": "ɐ"}}
# Spoken before a single word and cut away again. A whole sentence, because only
# after one do all voices make a real pause.
WORD_CARRIER = {"en": "This is the word."}


def speech_text(text: str, language_code: str) -> str:
    try:
        title_period = _TITLE_PERIOD[language_code]
    except KeyError:
        raise ValueError(f"no speech rules registered for language {language_code!r}") from None
    return _CLOCK_TIME.sub(_spoken_time, title_period.sub(r"\1", text))


def _spoken_time(match: re.Match) -> str:
    hour, minute = match.group(1), match.group(2)
    if minute == "00":
        return f"{hour} o'clock"
    if minute.startswith("0"):
        return f"{hour} oh {minute[1]}"
    return f"{hour} {minute}"


def word_phonemes(word: str, language_code: str, phonemes: Callable[[str], str]) -> str:
    """How a word sounds when it is spoken on its own."""
    return _WORD_PHONEMES.get(language_code, {}).get(word.lower()) or phonemes(word)
