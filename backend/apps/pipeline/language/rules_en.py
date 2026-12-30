import re

from .rules import Rules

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
)
