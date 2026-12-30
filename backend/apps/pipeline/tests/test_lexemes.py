import pytest

from apps.curriculum.models import Lexeme
from apps.curriculum.tests.factories import make_language, make_level
from apps.pipeline.language.words import WordForm
from apps.pipeline.lexemes import find_lexeme, lexeme_of

pytestmark = pytest.mark.django_db


@pytest.fixture
def language():
    return make_language()


def form(lemma, pos):
    return WordForm(lemma, pos, is_contraction=False)


def test_a_new_word_becomes_a_dictionary_word_of_unknown_level(language):
    assert find_lexeme(form("run", "VERB"), language) is None
    run = lexeme_of(form("run", "VERB"), language)
    assert (run.key, run.level, run.source) == ("run|VERB", None, Lexeme.FROM_STORY)
    assert lexeme_of(form("run", "VERB"), language) == run


def test_a_listed_word_wins_over_what_the_parser_took_it_for(language):
    listed = Lexeme.objects.create(
        language=language, lemma="cook", pos="VERB", level=make_level(language=language), source="list"
    )
    assert lexeme_of(form("cook", "NOUN"), language) == listed


def test_a_word_from_another_story_does_not_stand_for_its_namesake(language):
    book = lexeme_of(form("book", "NOUN"), language)
    assert lexeme_of(form("book", "VERB"), language) != book


@pytest.mark.parametrize(("lemma", "pos"), [("Deniz", "PROPN"), ("8:30", "NUM")])
def test_names_and_numbers_in_digits_are_no_dictionary_words(language, lemma, pos):
    assert lexeme_of(form(lemma, pos), language) is None
    assert not Lexeme.objects.exists()
