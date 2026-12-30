"""What a language needs to be cut into words and sentences. English has them in rules_en.py, and so on."""

import re
from dataclasses import dataclass
from functools import cache
from importlib import import_module
from pathlib import Path


@dataclass(frozen=True)
class Rules:
    word: re.Pattern[str]
    abbreviations: frozenset[str]
    """Words whose full stop does not end a sentence."""
    reporting_verbs: frozenset[str]
    """What follows a quote that belongs to the same sentence: "Where is it?" Mia asks."""
    capital_words: frozenset[str]
    """Dictionary words that are written with a capital letter although they are no names."""
    spelling: str
    """What a writer of the language has to know, as a sentence for the prompt."""
    parser_model: str
    """The model that the parser loads for this language."""


@cache
def rules_of(language_code: str) -> Rules:
    known = {path.stem.removeprefix("rules_") for path in Path(__file__).parent.glob("rules_*.py")}
    if language_code not in known:
        raise ValueError(f"no word and sentence rules for language {language_code!r}")
    return import_module(f".rules_{language_code}", __package__).RULES
