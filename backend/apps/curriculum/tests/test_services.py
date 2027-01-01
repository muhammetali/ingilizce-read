import pytest

from apps.curriculum.models import Lexeme, LexemeGloss
from apps.curriculum.services import keep_level_by_hand, write_general_meaning

from .factories import make_language, make_level

pytestmark = pytest.mark.django_db


@pytest.fixture
def word():
    level = make_level()
    return Lexeme.objects.create(language=level.language, lemma="lamp", pos="NOUN", level=level, source="list")


def test_a_general_meaning_that_is_there_stays_unless_it_is_replaced(word):
    turkish = make_language()
    write_general_meaning(word, turkish, "lamba", replace=False)
    assert word.glosses.get().gloss == "lamba"
    # Another word came in place of the old one in a story: it keeps the meaning it has in the dictionary.
    write_general_meaning(word, turkish, "ışık", replace=False)
    assert word.glosses.get().gloss == "lamba"
    write_general_meaning(word, turkish, "ışık", replace=True)
    assert word.glosses.get().gloss == "ışık"
    write_general_meaning(word, make_language(), "Lampe", replace=True)
    assert LexemeGloss.objects.count() == 2


def test_a_level_that_a_person_gave_is_marked_as_given_by_hand(word):
    keep_level_by_hand(word)
    assert word.source == Lexeme.MANUAL
