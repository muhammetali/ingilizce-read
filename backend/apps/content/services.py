"""Every change to a story goes through here: its status, its sentences and its chunks."""

import unicodedata
from collections.abc import Sequence
from typing import NamedTuple

from django.core.exceptions import ValidationError
from django.db import transaction

from .models import Chunk, Sentence, Story, Token

Status = Story.Status

NEXT_STATUSES = {
    Status.DRAFT: {Status.IN_REVIEW, Status.ARCHIVED},
    Status.IN_REVIEW: {Status.DRAFT, Status.APPROVED, Status.ARCHIVED},
    Status.APPROVED: {Status.IN_REVIEW, Status.PUBLISHED, Status.ARCHIVED},
    Status.PUBLISHED: {Status.IN_REVIEW, Status.ARCHIVED},
    Status.ARCHIVED: set(),
}
# An approved text is the text that was read and listened to; to change it, take the story back first.
OPEN_FOR_CHANGES = {Status.DRAFT, Status.IN_REVIEW}


class SentenceDraft(NamedTuple):
    paragraph_index: int
    text: str
    tokens: Sequence[Token]
    """Unsaved, in reading order; their sentence and index are filled in here."""


@transaction.atomic
def change_status(story: Story, target: Story.Status) -> None:
    """Move a story to its next status. Approving has conditions: use `pipeline.services.approve_story`."""
    current = _locked(story).status
    if target not in NEXT_STATUSES[Status(current)]:
        raise ValidationError(
            f"“{story.title}” hikâyesinin durumu değiştirilemez: {Status(current).label} → {Status(target).label}."
        )
    story.status = target
    story.save(update_fields=("status", "updated_at"))


@transaction.atomic
def replace_sentences(story: Story, drafts: Sequence[SentenceDraft]) -> None:
    """Write the whole text of a story in place of the old one, and count its words."""
    check_open(story)
    paragraph = 0
    for index, draft in enumerate(drafts):
        if draft.paragraph_index not in ({0} if index == 0 else {paragraph, paragraph + 1}):
            raise ValueError(f"Sentence {index} skips a paragraph.")
        paragraph = draft.paragraph_index
        _check_text(draft.text)
        _check_tokens(draft.text, draft.tokens)

    story.sentences.all().delete()
    for index, draft in enumerate(drafts):
        sentence = Sentence.objects.create(
            story=story, index=index, paragraph_index=draft.paragraph_index, text=draft.text
        )
        for token_index, token in enumerate(draft.tokens):
            token.sentence, token.index = sentence, token_index
        Token.objects.bulk_create(draft.tokens)
    story.sentence_count = len(drafts)
    story.word_count = sum(len(draft.tokens) for draft in drafts)
    story.save(update_fields=("sentence_count", "word_count", "updated_at"))


@transaction.atomic
def replace_chunks(sentence: Sentence, chunks: Sequence[Chunk]) -> None:
    """Write the chunks of a sentence, unsaved and in reading order, in place of the old ones."""
    check_open(sentence.story)
    word_count, free_from = sentence.tokens.count(), 0
    for index, chunk in enumerate(chunks):
        if not free_from <= chunk.start_token <= chunk.end_token < word_count:
            raise ValueError(
                f"Chunk {chunk.start_token}-{chunk.end_token} overlaps another one, is out of order "
                f"or leaves the {word_count} words of the sentence."
            )
        free_from = chunk.end_token + 1
        chunk.sentence, chunk.index = sentence, index
    sentence.chunks.all().delete()
    Chunk.objects.bulk_create(chunks)


def _locked(story: Story) -> Story:
    """The stored story; nobody else changes it until the transaction ends."""
    return Story.objects.select_for_update().get(pk=story.pk)


def check_open(story: Story) -> None:
    """Raises when the text of the story may not change."""
    if _locked(story).status not in OPEN_FOR_CHANGES:
        raise ValidationError(f"“{story}” hikâyesinin metni değiştirilemez; önce incelemeye geri alın.")


def _check_text(text: str) -> None:
    if not text or text != text.strip() or text != unicodedata.normalize("NFC", text):
        raise ValueError(f"The sentence is empty, has outer spaces or is not in NFC form: {text!r}")
    # Python counts code points, the app counts UTF-16 units. They agree up to this character only.
    if max(text) > "\uffff":
        raise ValueError(f"The sentence has a character outside the Basic Multilingual Plane: {text!r}")


def _check_tokens(text: str, tokens: Sequence[Token]) -> None:
    if not tokens:
        raise ValueError(f"The sentence has no word: {text!r}")
    free_from = 0
    for token in tokens:
        # A slice past the end is cut silently, so its length is compared too.
        in_place = free_from <= token.start < token.end <= len(text)
        if not in_place or text[token.start : token.end] != token.text:
            raise ValueError(f"The word {token.text!r} is not at {token.start}-{token.end} of {text!r}, or overlaps.")
        free_from = token.end
