"""The forms in which the language model answers.

A text is as long as the field that keeps it allows: the field is the only place where that length is written. A number
stands here only for a text whose field takes any length.
"""

from typing import Annotated, Literal

from django.db.models import Model
from pydantic import BaseModel, ConfigDict, StringConstraints

from apps.assessment.models import Question, QuestionText
from apps.content.models import Chunk, ChunkGloss, SentenceNote, Story, StoryText, TokenGloss
from apps.curriculum.models import LexemeGloss


def _text(longest: int):
    return Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=longest)]


def _kept(model: type[Model], field: str):
    """A text that is kept in this field."""
    return _text(model._meta.get_field(field).max_length)


class Answer(BaseModel):
    model_config = ConfigDict(extra="forbid")


class StoryDraft(Answer):
    title: _kept(Story, "title")
    paragraphs: list[_text(4000)]
    summary: _text(300)


class TokenAnswer(Answer):
    index: int
    gloss: _kept(TokenGloss, "gloss")
    note: _kept(TokenGloss, "note") | None = None


class ChunkAnswer(Answer):
    start: int
    end: int
    kind: Literal[*Chunk.Kind.values]
    gloss: _kept(ChunkGloss, "gloss")
    note: _kept(ChunkGloss, "note") | None = None


class SentenceAnswer(Answer):
    index: int
    translation: _text(400)
    note: _kept(SentenceNote, "text") | None = None
    tokens: list[TokenAnswer]
    chunks: list[ChunkAnswer] = []


class QuestionAnswer(Answer):
    kind: Literal[*Question.Kind.values]
    prompt: _kept(Question, "prompt")
    options: list[_text(120)]
    answer: int
    evidence_sentence: int
    prompt_support: _kept(QuestionText, "prompt")
    options_support: list[_text(120)]
    explanation: _kept(QuestionText, "explanation")


class LexemeAnswer(Answer):
    lexeme: str
    gloss: _kept(LexemeGloss, "gloss")


class Explanation(Answer):
    """Of a part of a story: a long one is explained in several."""

    sentences: list[SentenceAnswer]
    lexemes: list[LexemeAnswer]


class Questions(Answer):
    title: _kept(StoryText, "title")
    questions: list[QuestionAnswer]
