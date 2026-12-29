"""Text as it is sent to the speech engine. The text shown to the learner never changes."""

import re

# The period after a title makes the engine pause between the title and the name.
_TITLE_PERIOD = {"en": re.compile(r"\b(Mr|Mrs|Ms|Dr)\.(?=\s+\w)")}
# "8:30" is otherwise read with a pause at the colon.
_CLOCK_TIME = re.compile(r"\b(\d{1,2}):(\d{2})\b")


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
