import pytest
from django.core.exceptions import ValidationError
from django.db import IntegrityError, transaction

from apps.curriculum.models import Course, GrammarTopic, Language, LevelText, Lexeme

from .factories import make_language, make_level, make_unit

pytestmark = pytest.mark.django_db


def refuses(create, constraint):
    with pytest.raises(IntegrityError, match=constraint), transaction.atomic():
        create()


def test_a_language_code_is_unique():
    make_language(code="x-same")
    refuses(lambda: make_language(code="x-same"), "code")


def test_a_course_needs_two_different_languages():
    language = make_language()
    refuses(
        lambda: Course.objects.create(code="c", learning_language=language, support_language=language, title="C"),
        "course_languages_differ",
    )


def test_a_pair_of_languages_has_one_course():
    pair = {"learning_language": make_language(), "support_language": make_language()}
    Course.objects.create(code="first", title="First", **pair)
    refuses(lambda: Course.objects.create(code="second", title="Second", **pair), "course_language_pair")


def test_level_codes_and_places_are_unique_within_a_language():
    level = make_level()
    refuses(lambda: make_level(language=level.language, code=level.code), "level_code")
    refuses(lambda: make_level(language=level.language, order=level.order), "level_order")
    make_level(code=level.code, order=level.order)  # another language may use the same ones


def test_a_level_cannot_ask_for_more_words_than_it_allows():
    refuses(lambda: make_level(min_words=121, max_words=120), "level_word_range")


@pytest.mark.parametrize("ratio", ["-0.01", "1.01"])
def test_the_known_ratio_is_a_share(ratio):
    refuses(lambda: make_level(min_known_ratio=ratio), "level_known_ratio_range")


def test_a_level_has_one_text_per_language():
    level, support = make_level(), make_language()
    LevelText.objects.create(level=level, language=support, title="One", description="One.")
    refuses(
        lambda: LevelText.objects.create(level=level, language=support, title="Two", description="Two."),
        "level_text_language",
    )


def test_a_word_is_unique_by_base_form_and_kind():
    language = make_language()
    word = Lexeme.objects.create(language=language, lemma="book", pos="NOUN")
    assert word.key == "book|NOUN"
    Lexeme.objects.create(language=language, lemma="book", pos="VERB")
    refuses(lambda: Lexeme.objects.create(language=language, lemma="book", pos="NOUN"), "lexeme_lemma_pos")


def test_a_place_in_a_level_holds_one_unit():
    unit = make_unit()
    refuses(lambda: make_unit(level=unit.level, order=unit.order), "unit_order")


@pytest.mark.parametrize(
    "build",
    [
        lambda language, level: GrammarTopic(language=language, code="t", title="T", intro_level=level, order=1),
        lambda language, level: Lexeme(language=language, lemma="go", pos="VERB", level=level),
    ],
    ids=["grammar topic", "word"],
)
def test_a_level_of_another_language_is_refused(build):
    language: Language = make_language()
    build(language, make_level(language=language)).full_clean()
    with pytest.raises(ValidationError, match="diline ait"):
        build(language, make_level()).full_clean()
