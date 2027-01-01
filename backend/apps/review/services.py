"""What a reviewer does with a story, one box of the page at a time."""

from collections.abc import Callable, Sequence
from typing import Any

from django.db import transaction
from django.db.models import Model
from django.http import Http404

from apps.assessment.models import QuestionText, WrongMeanings
from apps.content.models import (
    Chunk,
    ChunkGloss,
    SentenceNote,
    SentenceTranslation,
    Story,
    StoryText,
    Token,
    TokenGloss,
)
from apps.content.services import check_open, remove_chunk
from apps.core.models import ReviewedModel
from apps.curriculum.models import Language
from apps.pipeline.services import check_free

from . import forms

type Forms = list[forms.CorrectionForm]


def correction_forms(story: Story, language: Language, box: str, pk: int, data: Any = None) -> Forms:
    """The forms of a box, empty or filled in. `pk` is the record that the box is about, a part of the story."""
    build = _BOXES.get(box)
    if build is None:
        raise Http404
    return [
        form(data, instance=record, prefix=f"part-{number}", **extra)
        for number, (form, record, extra) in enumerate(build(story, language, pk))
    ]


@transaction.atomic
def save_corrections(story: Story, corrections: Sequence[forms.CorrectionForm]) -> None:
    """Save the changed parts of a valid box. Producing the story's explanations again keeps what is corrected."""
    check_open(story)
    check_free(story)
    changed = [form for form in corrections if form.has_changed()]
    for form in changed:
        form.store()
    for record in (form.instance for form in corrections if changed):
        if isinstance(record, ReviewedModel) and record.pk and not record.is_edited:
            record.is_edited = True
            record.save(update_fields=("is_edited", "updated_at"))


@transaction.atomic
def remove_phrase(chunk: Chunk) -> None:
    """Take away a chunk that is none."""
    check_free(chunk.sentence.story)
    remove_chunk(chunk)


def _part(records: Any, pk: int) -> Model:
    if record := records.filter(pk=pk).first():
        return record
    raise Http404


def _text(model: type[Model], language: Language, **owner: Model) -> Model:
    """The text in this language, or a new one: a story that was not explained can be filled in by hand."""
    return model.objects.filter(language=language, **owner).first() or model(language=language, **owner)


def _title(story: Story, language: Language, pk: int) -> list[tuple]:
    text = _text(StoryText, language, story=story)
    return [(forms.StoryTitleForm, story, {}), (forms.StoryTextForm, text, {})]


def _sentence(story: Story, language: Language, pk: int) -> list[tuple]:
    sentence = _part(story.sentences, pk)
    return [
        (forms.TranslationForm, _text(SentenceTranslation, language, sentence=sentence), {}),
        (forms.NoteForm, _text(SentenceNote, language, sentence=sentence), {}),
    ]


def _word(story: Story, language: Language, pk: int) -> list[tuple]:
    token = _part(Token.objects.filter(sentence__story=story), pk)
    return [
        (forms.GlossForm, _text(TokenGloss, language, token=token), {}),
        (forms.TokenForm, token, {"language": language}),
    ]


def _chunk(story: Story, language: Language, pk: int) -> list[tuple]:
    chunk = _part(Chunk.objects.filter(sentence__story=story), pk)
    return [(forms.ChunkGlossForm, _text(ChunkGloss, language, chunk=chunk), {}), (forms.ChunkForm, chunk, {})]


def _question(story: Story, language: Language, pk: int) -> list[tuple]:
    question = _part(story.questions, pk)
    text = _text(QuestionText, language, question=question)
    # The same object: the number of options is compared after both parts are filled in.
    text.question = question
    return [(forms.QuestionForm, question, {}), (forms.QuestionTextForm, text, {})]


def _word_question(story: Story, language: Language, pk: int) -> list[tuple]:
    token = _part(Token.objects.filter(sentence__story=story), pk)
    return [(forms.WrongMeaningsForm, _text(WrongMeanings, language, token=token), {})]


_BOXES: dict[str, Callable[[Story, Language, int], list[tuple]]] = {
    "title": _title,
    "sentence": _sentence,
    "word": _word,
    "chunk": _chunk,
    "question": _question,
    "word-question": _word_question,
}
