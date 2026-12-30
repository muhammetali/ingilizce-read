"""The forms in which the language model answers."""

from typing import Annotated, Literal

from pydantic import BaseModel, ConfigDict, StringConstraints

from apps.assessment.models import Question
from apps.content.models import Chunk


def _text(longest: int):
    return Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=longest)]


class Answer(BaseModel):
    model_config = ConfigDict(extra="forbid")


class StoryDraft(Answer):
    title: _text(80)
    paragraphs: list[_text(4000)]
    summary: _text(300)


class TokenAnswer(Answer):
    index: int
    gloss: _text(40)
    note: _text(80) | None = None


class ChunkAnswer(Answer):
    start: int
    end: int
    kind: Literal[*Chunk.Kind.values]
    gloss: _text(60)
    note: _text(80) | None = None


class SentenceAnswer(Answer):
    index: int
    translation: _text(400)
    note: _text(200) | None = None
    tokens: list[TokenAnswer]
    chunks: list[ChunkAnswer] = []


class QuestionAnswer(Answer):
    kind: Literal[*Question.Kind.values]
    prompt: _text(200)
    options: list[_text(120)]
    answer: int
    evidence_sentence: int
    prompt_support: _text(200)
    options_support: list[_text(120)]
    explanation: _text(160)


class LexemeAnswer(Answer):
    lexeme: str
    gloss: _text(60)


class Explanation(Answer):
    """Of a part of a story: a long one is explained in several."""

    sentences: list[SentenceAnswer]
    lexemes: list[LexemeAnswer]


class Questions(Answer):
    title: _text(80)
    questions: list[QuestionAnswer]
