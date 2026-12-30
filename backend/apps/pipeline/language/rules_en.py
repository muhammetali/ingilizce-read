import re

from .rules import Respelling, Rules

_BASE = frozenset({"VB", "VBP"})  # to close, they close
_THIRD = frozenset({"VBZ"})  # she uses

RULES = Rules(
    # A number with inner separators ("8:30", "2.5"), or a run of letters and digits
    # that may be joined by apostrophes or hyphens ("don't", "well-known").
    word=re.compile(r"\d+(?:[.,:]\d+)+|[^\W_]+(?:['\-][^\W_]+)*"),
    abbreviations=frozenset({"Mr", "Mrs", "Ms", "Dr"}),
    reporting_verbs=frozenset(
        {
            *("says", "asks", "shouts", "answers", "replies", "whispers", "cries", "calls", "thinks", "adds", "yells"),
            *("said", "asked", "shouted", "answered", "replied", "whispered", "cried", "called", "thought", "added"),
            "yelled",
        }
    ),
    capital_words=frozenset(
        {
            *("I", "English", "Turkish"),
            *("Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"),
            *("January", "February", "March", "April", "May", "June"),
            *("July", "August", "September", "October", "November", "December"),
        }
    ),
    spelling="Use American spelling.",
    parser_model="en_core_web_sm",
    respellings=(
        Respelling("read", frozenset({"VBD", "VBN"}), "red"),
        Respelling("close", _BASE, "cloze"),
        Respelling("use", _BASE, "yooz"),
        Respelling("uses", _THIRD, "yoozes"),
        Respelling("used", frozenset({"VBD"}), "yoost", before="to"),
        Respelling("live", _BASE, "liv"),
        Respelling("lives", _THIRD, "livz"),
        Respelling("excuse", _BASE, "excuze"),
        Respelling("tear", _BASE, "tare"),
        Respelling("tears", _THIRD, "tares"),
        Respelling("wind", _BASE, "wined"),
    ),
    alone={"a": "ɐ"},
    weak_words=frozenset({"has"}),
    carriers=("This is the word.", "Listen to the word."),
    voice_sample="Hello! I will read the stories to you. Listen to every word, and take your time.",
)
