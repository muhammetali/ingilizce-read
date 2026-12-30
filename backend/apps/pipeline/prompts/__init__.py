"""What the language model is told. Each prompt is a file next to this one.

A file starts with its version, to compare what different versions produced: raise it with every change. What was
really sent is kept with every call.
"""

import string
from dataclasses import dataclass
from functools import cache
from pathlib import Path

FOLDER = Path(__file__).parent


@dataclass(frozen=True)
class Prompt:
    name: str
    version: int
    system: str
    user: str


@cache
def _template(name: str) -> Prompt:
    head, _, rest = (FOLDER / f"{name}.md").read_text(encoding="utf-8").partition("--- system\n")
    system, _, user = rest.partition("--- user\n")
    return Prompt(name, int(head.removeprefix("version:")), system.strip(), user.strip())


def text_of(name: str) -> str:
    """The prompt without its values, to notice that it changed."""
    template = _template(name)
    return f"{template.system}\n{template.user}"


def notes(learning_language: str, support_language: str) -> str:
    """What the model has to know about explaining the one language in the other, if anyone wrote it down."""
    file = FOLDER / "notes" / f"{learning_language}-{support_language}.md"
    return file.read_text(encoding="utf-8") if file.exists() else ""


def fill(name: str, **values: object) -> Prompt:
    """The prompt with its blanks filled in. Every value must have its blank, and every blank its value."""
    template = _template(name)
    blanks = {
        blank for text in (template.system, template.user) for _, blank, *_ in string.Formatter().parse(text) if blank
    }
    if blanks != values.keys():
        raise ValueError(f"The prompt {name} and its values differ in: {', '.join(sorted(blanks ^ values.keys()))}")
    return Prompt(name, template.version, template.system.format(**values), template.user.format(**values))
