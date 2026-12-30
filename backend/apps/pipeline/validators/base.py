"""What the checks look at and what they say. They ask neither the database nor a provider."""

from collections.abc import Mapping, Sequence
from dataclasses import dataclass
from enum import StrEnum

from apps.content.models import Token
from apps.curriculum.models import GrammarTopic, Language, Level, Lexeme
from apps.pipeline.providers.base import ParsedToken


class Severity(StrEnum):
    ERROR = "error"
    """Nobody can approve the story like this."""
    WARNING = "warning"


@dataclass(frozen=True)
class Issue:
    code: str
    severity: Severity
    message: str
    """For the person who reviews the story, and for the model that repairs it."""
    sentence_index: int | None = None
    """None when it is about the whole story."""


@dataclass(frozen=True)
class CheckedSentence:
    index: int
    text: str
    words: Sequence[Token]
    parsed: Sequence[ParsedToken]


@dataclass(frozen=True)
class Subject:
    level: Level
    """The rules of the story. All numbers come from here."""
    language_code: str
    sentences: Sequence[CheckedSentence]
    targets: Sequence[Lexeme]
    """The words that the story is there to teach."""
    banned_terms: frozenset[str]
    topics: Mapping[str, GrammarTopic]
    """The grammar topics of the language by their code."""
    question_words: Sequence[tuple[str, Level | None]] = ()
    """The dictionary words of the questions with their level, once there are questions."""
    translations: Sequence[tuple[Language, str]] = ()
    """All translated sentences of a language as one text, once there are any."""

    @property
    def words(self) -> list[Token]:
        return [word for sentence in self.sentences for word in sentence.words]
