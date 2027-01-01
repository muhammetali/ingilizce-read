"""What the review page shows of a story, read in a fixed number of queries."""

from dataclasses import dataclass, field
from itertools import groupby
from typing import Any

from django.db.models import Prefetch, QuerySet

from apps.assessment.models import QuestionText
from apps.audio.models import Narration, SentenceAudio, Voice
from apps.audio.selectors import required_voices
from apps.content.models import (
    Chunk,
    ChunkGloss,
    Sentence,
    SentenceNote,
    SentenceTranslation,
    Story,
    Token,
    TokenGloss,
)
from apps.curriculum.models import Language
from apps.pipeline.steps.speak import unspoken
from apps.remote_config.services import app_config

LEAD_SETTINGS = "highlight_lead_ms_"
"""One setting for each kind of phone."""


@dataclass(frozen=True)
class Word:
    before: str
    """What stands between the word and the one before it."""
    token: Token
    gloss: TokenGloss | None


@dataclass(frozen=True)
class Phrase:
    chunk: Chunk
    text: str
    gloss: ChunkGloss | None


@dataclass
class Line:
    """A sentence with everything a reader gets to see of it."""

    sentence: Sentence
    words: list[Word]
    after: str
    translation: SentenceTranslation | None
    note: SentenceNote | None
    phrases: list[Phrase]
    listen: list[Voice] = field(default_factory=list)
    """The voices that are not sure how they said it."""
    unspoken: list[Voice] = field(default_factory=list)
    """The voices that have not said it the way it is now."""


def paragraphs_of(story: Story, language: Language) -> list[list[Line]]:
    def texts(name: str, records: QuerySet) -> Prefetch:
        return Prefetch(name, records.filter(language=language), to_attr="shown")

    sentences = story.sentences.prefetch_related(
        Prefetch(
            "tokens", Token.objects.select_related("lexeme").prefetch_related(texts("glosses", TokenGloss.objects))
        ),
        Prefetch("chunks", Chunk.objects.prefetch_related(texts("glosses", ChunkGloss.objects))),
        texts("translations", SentenceTranslation.objects),
        Prefetch("notes", SentenceNote.objects.filter(language=language), to_attr="shown_notes"),
    )
    lines = [_line(sentence) for sentence in sentences]
    for voice in required_voices(story):
        for index in unspoken(story, voice):
            lines[index].unspoken.append(voice)
        doubtful = SentenceAudio.objects.filter(sentence__story=story, voice=voice, needs_review=True)
        for index in doubtful.values_list("sentence__index", flat=True):
            lines[index].listen.append(voice)
    return [list(group) for _, group in groupby(lines, key=lambda line: line.sentence.paragraph_index)]


def questions_of(story: Story, language: Language) -> list[dict[str, Any]]:
    shown = Prefetch("texts", QuestionText.objects.filter(language=language), to_attr="shown")
    sentences = dict(story.sentences.values_list("index", "text"))
    questions = []
    for question in story.questions.prefetch_related(shown):
        text = _first(question.shown)
        translated = text.options if text else [""] * len(question.options)
        options = [
            {"text": option, "support": support, "is_answer": number == question.answer}
            for number, (option, support) in enumerate(zip(question.options, translated, strict=False))
        ]
        questions.append(
            {
                "question": question,
                "text": text,
                "options": options,
                "evidence": sentences.get(question.evidence_sentence),
            }
        )
    return questions


def players_of(story: Story, lines: list[Line]) -> list[Narration]:
    """The sounds that can be followed word by word. One from before a rewritten sentence cannot."""
    counts = [len(line.words) for line in lines]
    narrations = story.narrations.select_related("voice").filter(voice__in=required_voices(story))
    return [
        narration
        for narration in narrations.order_by("-voice__is_default", "voice__code")
        if [len(entry["tokens"]) for entry in narration.timings] == counts
    ]


def highlight_lead_ms() -> int:
    """How far the marker of a word is ahead of its sound, in milliseconds.

    The number is the app's own setting, as it stands now. Where the phones differ, the page shows the earliest that a
    reader can see the marker move.
    """
    return max(value for key, value in app_config().items() if key.startswith(LEAD_SETTINGS))


def _line(sentence: Sentence) -> Line:
    words, end = [], 0
    for token in sentence.tokens.all():
        words.append(Word(sentence.text[end : token.start], token, _first(token.shown)))
        end = token.end
    tokens = [word.token for word in words]
    phrases = [
        Phrase(
            chunk,
            sentence.text[tokens[chunk.start_token].start : tokens[chunk.end_token].end],
            _first(chunk.shown),
        )
        for chunk in sentence.chunks.all()
    ]
    return Line(sentence, words, sentence.text[end:], _first(sentence.shown), _first(sentence.shown_notes), phrases)


def _first[T](records: list[T]) -> T | None:
    return records[0] if records else None
