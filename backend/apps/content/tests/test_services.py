from itertools import product

import pytest
from django.core.exceptions import ValidationError

from apps.content.models import Chunk, Story, Token
from apps.content.services import (
    SentenceDraft,
    change_status,
    place_at_the_end,
    remove_chunk,
    replace_chunks,
    replace_sentence,
    replace_sentences,
)

from .factories import make_draft, make_story

pytestmark = pytest.mark.django_db

ALLOWED = {
    ("draft", "in_review"),
    ("in_review", "draft"),
    ("in_review", "approved"),
    ("approved", "in_review"),
    ("approved", "published"),
    ("published", "in_review"),
    ("draft", "archived"),
    ("in_review", "archived"),
    ("approved", "archived"),
    ("published", "archived"),
}


@pytest.mark.parametrize(("current", "target"), list(product(Story.Status.values, repeat=2)))
def test_only_the_listed_status_changes_are_possible(current, target):
    story = make_story(status=current)
    if (current, target) in ALLOWED:
        change_status(story, target)
        expected = target
    else:
        with pytest.raises(ValidationError, match="durumu değiştirilemez"):
            change_status(story, target)
        expected = current
    assert story.status == expected
    story.refresh_from_db()
    assert story.status == expected


def test_a_status_change_looks_at_the_database_and_not_at_an_old_copy():
    story = make_story(status="in_review")
    Story.objects.filter(pk=story.pk).update(status="archived")
    with pytest.raises(ValidationError):
        change_status(story, Story.Status.APPROVED)


def test_a_status_change_saves_nothing_else():
    story = make_story()
    story.title = "Not saved"
    change_status(story, Story.Status.IN_REVIEW)
    story.refresh_from_db()
    assert story.title == "The Wrong Bus"


def test_writing_a_text_replaces_the_old_one_and_counts_the_words():
    story = make_story("An old sentence.", "Another one.")
    replace_sentences(story, [make_draft("Deniz gets on the bus."), make_draft("The bus stops.", 1)])
    story.refresh_from_db()
    assert (story.sentence_count, story.word_count) == (2, 8)
    first, second = story.sentences.all()
    assert (first.index, first.paragraph_index, second.index, second.paragraph_index) == (0, 0, 1, 1)
    words = list(first.tokens.values_list("index", "text", "start", "end"))
    assert words == [(0, "Deniz", 0, 5), (1, "gets", 6, 10), (2, "on", 11, 13), (3, "the", 14, 17), (4, "bus", 18, 21)]


def word(text, start, end):
    return Token(text=text, start=start, end=end, lemma=text, pos="NOUN")


@pytest.mark.parametrize(
    "tokens",
    [
        [],
        [word("bus", 0, 3)],
        [word("bus", 4, 8)],
        [word("The", 0, 3), word("he", 1, 3)],
        [word("bus", 4, 7), word("The", 0, 3)],
        [word("", 4, 4)],
        [word("bus", 4, 99)],
    ],
    ids=["none", "wrong place", "one letter too long", "overlap", "out of order", "empty", "past the end"],
)
def test_words_must_match_the_text_in_order(tokens):
    story = make_story("It stays.")
    with pytest.raises(ValueError, match="word"):
        replace_sentences(story, [SentenceDraft(0, "The bus", tokens)])
    assert story.sentences.get().text == "It stays."


@pytest.mark.parametrize("text", ["", " The bus", "The bus\n", "Cafe\u0301", "The 🚌 stops"])
def test_a_text_the_app_would_count_differently_is_refused(text):
    with pytest.raises(ValueError, match="The sentence"):
        replace_sentences(make_story(), [make_draft(text)])


@pytest.mark.parametrize("paragraphs", [(1,), (0, 2), (0, 1, 0)])
def test_paragraphs_are_numbered_without_gaps(paragraphs):
    with pytest.raises(ValueError, match="paragraph"):
        replace_sentences(make_story(), [make_draft("The bus stops.", number) for number in paragraphs])


def chunk(start, end):
    return Chunk(start_token=start, end_token=end, kind=Chunk.Kind.PHRASAL_VERB)


def test_chunks_replace_the_old_ones_in_order():
    sentence = make_story("Deniz gets on the bus.").sentences.get()
    replace_chunks(sentence, [chunk(0, 4)])
    replace_chunks(sentence, [chunk(1, 2), chunk(3, 4)])
    assert list(sentence.chunks.values_list("index", "start_token", "end_token")) == [(0, 1, 2), (1, 3, 4)]


@pytest.mark.parametrize("ranges", [[(1, 2), (2, 3)], [(3, 4), (1, 2)], [(2, 1)], [(4, 5)]])
def test_chunks_that_overlap_or_leave_the_sentence_are_refused(ranges):
    sentence = make_story("Deniz gets on the bus.").sentences.get()
    replace_chunks(sentence, [chunk(0, 1)])
    with pytest.raises(ValueError, match="Chunk"):
        replace_chunks(sentence, [chunk(*pair) for pair in ranges])
    assert sentence.chunks.get().end_token == 1


@pytest.mark.parametrize("status", ["approved", "published", "archived"])
def test_the_text_of_an_approved_story_does_not_change(status):
    story = make_story("The bus stops.", status=status)
    with pytest.raises(ValidationError, match="incelemeye geri alın"):
        replace_sentences(story, [make_draft("Another text.")])
    with pytest.raises(ValidationError, match="incelemeye geri alın"):
        replace_chunks(story.sentences.get(), [chunk(0, 1)])


def test_a_sentence_is_replaced_and_its_neighbours_are_not():
    story = make_story("The bus stops.", "Deniz gets off.")
    first, second = story.sentences.all()
    replace_chunks(first, [chunk(0, 1)])
    kept = list(second.tokens.values_list("pk", flat=True))
    draft = make_draft("The old bus stops here.")
    replace_sentence(first, draft.text, draft.tokens)
    story.refresh_from_db()
    assert list(story.sentences.values_list("text", flat=True)) == ["The old bus stops here.", "Deniz gets off."]
    assert [token.text for token in story.sentences.first().tokens.all()] == ["The", "old", "bus", "stops", "here"]
    assert not first.chunks.exists()
    assert list(second.tokens.values_list("pk", flat=True)) == kept
    assert (story.sentence_count, story.word_count) == (2, 8)


def test_a_sentence_with_words_that_are_not_its_own_is_refused():
    sentence = make_story("The bus stops.").sentences.get()
    with pytest.raises(ValueError, match="is not at"):
        replace_sentence(sentence, "The tram stops.", make_draft("The bus stops.").tokens)
    sentence.refresh_from_db()
    assert sentence.text == "The bus stops."


def test_the_chunks_after_a_removed_one_move_up():
    sentence = make_story("Deniz gets on the big bus.").sentences.get()
    replace_chunks(sentence, [chunk(0, 1), chunk(2, 3), chunk(4, 5)])
    remove_chunk(sentence.chunks.get(index=1))
    assert list(sentence.chunks.values_list("index", "start_token")) == [(0, 0), (1, 4)]


def test_a_story_without_a_place_comes_after_the_last_one_of_its_unit():
    first = make_story(order=4)
    story = Story(unit=first.unit, order=None, title="-")
    place_at_the_end(story)
    assert story.order == 5
    alone = Story(unit=make_story().unit.level.units.create(order=99, title="Another"), order=None, title="-")
    place_at_the_end(alone)
    assert alone.order == 1
    # Its own place does not count: the only story of a unit stays the first.
    place_at_the_end(first)
    assert first.order == 1
