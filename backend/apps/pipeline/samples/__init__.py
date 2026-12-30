"""Stories written by hand, one folder per course: the answers of the fake providers and the `make demo-content`."""

import json
from dataclasses import dataclass
from functools import cache
from pathlib import Path
from typing import Any

FOLDER = Path(__file__).parent


@dataclass(frozen=True)
class Sample:
    course: str
    unit: dict[str, Any]
    brief: str
    story: dict[str, Any]
    """What the model answers when it is asked to write."""
    words: list[tuple[str, list[list[str]]]]
    """Every sentence with the base form and the part of speech of its words."""
    question_words: list[tuple[str, list[list[str]]]]
    """The same for every question and its options."""
    annotation: dict[str, Any]
    """What the model answers when it is asked to explain."""


@cache
def load_samples() -> tuple[Sample, ...]:
    return tuple(
        Sample(course=path.parent.name, **json.loads(path.read_text(encoding="utf-8")))
        for path in sorted(FOLDER.glob("*/story-*.json"))
    )


@cache
def load_voices(course: str) -> tuple[dict[str, Any], ...]:
    """The voices of a course that has no real ones yet."""
    return tuple(json.loads((FOLDER / course / "voices.json").read_text(encoding="utf-8")))
