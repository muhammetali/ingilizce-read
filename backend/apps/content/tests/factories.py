import re

from apps.content.models import Story, Token
from apps.content.services import SentenceDraft, replace_sentences
from apps.curriculum.models import PartOfSpeech
from apps.curriculum.tests.factories import make_unit


def make_draft(text: str, paragraph_index: int = 0) -> SentenceDraft:
    """A sentence whose words are its runs of letters; enough for tests, the real rules are in `pipeline`."""
    tokens = [
        Token(text=word[0], start=word.start(), end=word.end(), lemma=word[0].lower(), pos=PartOfSpeech.NOUN)
        for word in re.finditer(r"[^\W_]+", text)
    ]
    return SentenceDraft(paragraph_index, text, tokens)


def make_story(*sentences: str, status: str = Story.Status.DRAFT, **values) -> Story:
    if "unit" not in values:
        values["unit"] = make_unit()
    story = Story.objects.create(**{"order": 1, "title": "The Wrong Bus", **values})
    if sentences:
        replace_sentences(story, [make_draft(text) for text in sentences])
    if status != Story.Status.DRAFT:
        Story.objects.filter(pk=story.pk).update(status=status)
        story.refresh_from_db()
    return story
