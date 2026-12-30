"""What a language needs to be cut into words and sentences. English has them in rules_en.py, and so on."""

import re
from collections.abc import Mapping
from dataclasses import dataclass
from functools import cache
from importlib import import_module
from pathlib import Path
from typing import NamedTuple


class Respelling(NamedTuple):
    """One spelling, two sounds: how to write a word so that a voice cannot take it for the other one."""

    word: str
    tags: frozenset[str]
    """The fine tags of the parser with which the word sounds like this."""
    spoken_as: str
    before: str = ""
    """Only in front of this word."""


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
    respellings: tuple[Respelling, ...]
    alone: Mapping[str, str]
    """Words that a voice would read as the name of a letter when they stand alone, with their sound (IPA)."""
    weak_words: frozenset[str]
    """Verbs and other words with a meaning that are always weaker in a sentence than alone, in lower case."""
    carriers: tuple[str, ...]
    """Spoken before a word that is recorded alone, and cut away again. Whole sentences: only after one do all voices
    make a real pause. Even then a voice runs into some word now and again; that word is spoken after the next one."""
    voice_sample: str
    """What a voice says to introduce itself in the panel."""


@cache
def rules_of(language_code: str) -> Rules:
    known = {path.stem.removeprefix("rules_") for path in Path(__file__).parent.glob("rules_*.py")}
    if language_code not in known:
        raise ValueError(f"no word and sentence rules for language {language_code!r}")
    return import_module(f".rules_{language_code}", __package__).RULES
