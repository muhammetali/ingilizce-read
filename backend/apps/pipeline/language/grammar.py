"""Which grammar topics a sentence uses. English is looked at in grammar_en.py, and so on.

This is no full analysis: it looks for the structures that a learner of a level must not meet yet.
"""

from collections.abc import Sequence
from importlib import import_module
from pathlib import Path
from typing import NamedTuple

from apps.pipeline.providers.base import ParsedToken


class GrammarUse(NamedTuple):
    topic: str
    """The code of a `GrammarTopic`."""
    words: str
    """The words that show it."""
    is_certain: bool = True
    """False where the structure is often taken for another one, or hurts a learner little."""


def grammar_uses(parsed: Sequence[ParsedToken], language_code: str) -> list[GrammarUse]:
    known = {path.stem.removeprefix("grammar_") for path in Path(__file__).parent.glob("grammar_*.py")}
    if language_code not in known:
        raise ValueError(f"no grammar rules for language {language_code!r}")
    return import_module(f".grammar_{language_code}", __package__).find(parsed)
