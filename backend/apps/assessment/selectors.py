"""What a story is asked about without being stored: questions about what a word means in its sentence, made from the
meanings of the words.

The same story always gives the same questions. The right answer is the meaning that the word has in its sentence;
a wrong meaning is corrected there.
"""

import hashlib
from collections.abc import Callable, Iterable
from dataclasses import dataclass
from functools import cache

from django.db.models import Exists, OuterRef

from apps.content.models import Chunk, Story, Token, TokenGloss
from apps.curriculum.models import Language, PartOfSpeech

from .meanings import mean_alike
from .models import WrongMeanings

QUESTION_COUNT = 4
"""The app asks some of these, first those about words that the reader has looked up."""

ASKED = {PartOfSpeech.NOUN, PartOfSpeech.VERB, PartOfSpeech.ADJ, PartOfSpeech.ADV}
"""The words with a meaning of their own; the others only hold a sentence together."""


@dataclass(frozen=True)
class WordQuestion:
    token: Token
    options: list[str]
    answer: int


def word_questions(story: Story, language: Language) -> list[WordQuestion]:
    """First the words that the story teaches, then those above its level, then the rarest others."""
    own = _meanings(language, token__sentence__story=story)
    chosen = dict(
        WrongMeanings.objects.filter(language=language, token__sentence__story=story).values_list("token", "options")
    )

    @cache
    def neighbours() -> list[TokenGloss]:
        """Only what was read and approved: this story is asked with it."""
        others = story.unit.stories.filter(status__in=(Story.Status.APPROVED, Story.Status.PUBLISHED))
        return _meanings(language, token__sentence__story__in=others.exclude(pk=story.pk))

    questions = []
    for meaning in _worth_asking(story, own):
        wrong = chosen.get(meaning.token_id, [])
        if not wrong or any(mean_alike(option, meaning.gloss) for option in wrong):
            wrong = _wrong_answers(meaning, own, neighbours)
        if len(wrong) == WrongMeanings.COUNT:
            texts = [meaning.gloss, *wrong]
            options = _mixed(dict(zip(texts, texts, strict=True)), f"{story.public_id} {meaning.token.lexeme.key}")
            questions.append(WordQuestion(meaning.token, options, options.index(meaning.gloss)))
        if len(questions) == QUESTION_COUNT:
            break
    return questions


def _meanings(language: Language, **where: object) -> list[TokenGloss]:
    """What each dictionary word means where it comes up first, in reading order.

    Inside a chunk a word does not count: in "half past eight" nobody can say what "past" means.
    """
    chunks = Chunk.objects.filter(
        sentence=OuterRef("token__sentence"),
        start_token__lte=OuterRef("token__index"),
        end_token__gte=OuterRef("token__index"),
    )
    glosses = (
        TokenGloss.objects.filter(~Exists(chunks), language=language, token__lexeme__pos__in=ASKED, **where)
        .select_related("token__lexeme__level", "token__sentence")
        .order_by("token__sentence__story__order", "token__sentence__index", "token__index")
    )
    first: dict[int, TokenGloss] = {}
    for gloss in glosses:
        first.setdefault(gloss.token.lexeme_id, gloss)
    return list(first.values())


def _worth_asking(story: Story, meanings: Iterable[TokenGloss]) -> list[TokenGloss]:
    taught = set(story.target_lexemes.values_list("pk", flat=True))
    order = story.unit.level.order

    def place(meaning: TokenGloss) -> tuple[int, int]:
        lexeme = meaning.token.lexeme
        if lexeme.pk in taught:
            group = 0
        elif lexeme.level is None:
            group = 2
        else:
            group = 1 if lexeme.level.order > order else 3
        return group, -(lexeme.rank or 0)

    # An adverb is asked only when it is new: "very" and "now" tell little about what was understood.
    asked = (meaning for meaning in meanings if meaning.token.lexeme.pos != PartOfSpeech.ADV or place(meaning)[0] < 2)
    # Words that are worth the same come from anywhere in the story, not all from its beginning.
    mixed = _mixed({meaning.token.lexeme.key: meaning for meaning in asked}, str(story.public_id))
    return sorted(mixed, key=place)


def _wrong_answers(meaning: TokenGloss, own: list[TokenGloss], neighbours: Callable[[], list[TokenGloss]]) -> list[str]:
    """Meanings of other words of the same kind, from this story and only if need be from others of its unit."""
    lexeme, wrong = meaning.token.lexeme, []
    for source in (lambda: own, neighbours):
        alike = {
            other.token.lexeme.key: other.gloss
            for other in source()
            if other.token.lexeme.pos == lexeme.pos and other.token.lexeme_id != lexeme.pk
        }
        for gloss in _mixed(alike, lexeme.key):
            if not any(mean_alike(gloss, taken) for taken in (meaning.gloss, *wrong)):
                wrong.append(gloss)
            if len(wrong) == WrongMeanings.COUNT:
                return wrong
    return wrong


def _mixed[T](items: dict[str, T], seed: str) -> list[T]:
    """In an order that looks random and never changes, not even with another version of Python."""
    return [items[key] for key in sorted(items, key=lambda key: hashlib.sha256(f"{seed} {key}".encode()).digest())]
