"""What the panel may read of the production line."""

from collections.abc import Mapping

from apps.audio.models import Voice
from apps.content.models import Story

from .language.words import WordForm
from .lexemes import is_dictionary_word
from .steps import speak
from .validators import Severity


def unspoken(story: Story, voice: Voice) -> list[int]:
    """The sentences whose sound in this voice is missing, or was made from another text."""
    return speak.unspoken(story, voice)


def belongs_in_dictionary(lemma: str, pos: str, *, is_contraction: bool) -> bool:
    """Whether a word with this base form has an entry with a general meaning; names and the like have none."""
    return is_dictionary_word(WordForm(lemma, pos, is_contraction))


def is_error(issue: Mapping[str, object]) -> bool:
    """Whether an issue of a report stops the approval, and is not only something to look at."""
    return issue["severity"] == Severity.ERROR
