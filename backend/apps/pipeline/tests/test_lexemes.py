import pytest

from apps.content.models import Token
from apps.content.tests.factories import make_story
from apps.curriculum.models import Lexeme, LexemeGloss
from apps.curriculum.tests.factories import make_language, make_level, make_unit
from apps.pipeline.language.words import WordForm
from apps.pipeline.lexemes import find_lexeme, forget_unused, lexeme_of
from apps.pipeline.services import rename_word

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


def test_only_the_words_of_stories_that_nothing_has_any_more_are_forgotten(language):
    in_a_story, left_over, taught = (lexeme_of(form(lemma, "NOUN"), language) for lemma in ("bus", "zorb", "tram"))
    LexemeGloss.objects.create(lexeme=left_over, language=make_language(), gloss="?")
    level = make_level(language=language)
    by_hand = Lexeme.objects.create(language=language, lemma="car", pos="NOUN")
    listed = Lexeme.objects.create(language=language, lemma="red", pos="ADJ", level=level, source="list")
    elsewhere = lexeme_of(form("zorb", "NOUN"), make_language())
    story = make_story("The bus.", unit=make_unit(level=level))
    assert Token.objects.filter(sentence__story=story, text="bus").update(lexeme=in_a_story) == 1
    story.target_lexemes.add(taught)

    assert forget_unused(language) == 1
    assert set(Lexeme.objects.all()) == {in_a_story, taught, by_hand, listed, elsewhere}
    assert not LexemeGloss.objects.exists()
    assert forget_unused(language) == 0


def test_a_word_with_another_base_form_gets_the_dictionary_word_that_goes_with_it(language):
    story = make_story("The childs.", unit=make_unit(level=make_level(language=language)))
    word = Token.objects.get(sentence__story=story, text="childs")
    word.lexeme = lexeme_of(form("childs", "NOUN"), language)
    word.save()
    word.lemma = "child"
    rename_word(word)
    word.refresh_from_db()
    assert (word.lemma, word.lexeme.key, word.lexeme.source) == ("child", "child|NOUN", Lexeme.FROM_STORY)
    # The story was the only one with the word that the parser had made up.
    assert list(Lexeme.objects.values_list("lemma", flat=True)) == ["child"]
    word.pos = "PROPN"
    rename_word(word)
    word.refresh_from_db()
    assert (word.lexeme, Lexeme.objects.count()) == (None, 0)
