import pytest
from django.core.exceptions import ValidationError

from apps.assessment.models import Question, QuestionText, VocabItem
from apps.content.tests.factories import make_story
from apps.curriculum.tests.factories import make_language

from .factories import make_question

pytestmark = pytest.mark.django_db


@pytest.fixture
def story():
    return make_story("Deniz gets on the bus.")


def test_good_questions_pass(story):
    make_question(story).full_clean()
    make_question(story, kind=Question.Kind.TRUE_FALSE, options=["True", "False"], answer=1).full_clean()


@pytest.mark.parametrize(
    ("values", "field"),
    [
        ({"options": ["Yes", "No"]}, "options"),
        ({"options": ["Yes", "Yes", "No"]}, "options"),
        ({"options": ["Yes", " ", "No"]}, "options"),
        ({"options": "Yes, no, maybe"}, "options"),
        ({"kind": Question.Kind.TRUE_FALSE}, "options"),
        ({"answer": 3}, "answer"),
        ({"evidence_sentence": 1}, "evidence_sentence"),
    ],
)
def test_a_question_nobody_can_answer_is_refused(story, values, field):
    with pytest.raises(ValidationError) as error:
        make_question(story, **values).full_clean()
    assert field in error.value.message_dict


def test_a_place_in_the_test_holds_one_question(story):
    make_question(story).save()
    with pytest.raises(ValidationError):
        make_question(story).full_clean()


def test_the_translation_has_as_many_options_as_the_question(story):
    question = make_question(story)
    question.save()
    text = QuestionText(question=question, language=make_language(), prompt="Deniz nerede?", explanation="İlk cümle.")
    text.options = ["Otobüste", "Evde", "Dükkânda"]
    text.full_clean()
    text.options = ["Otobüste", "Evde"]
    with pytest.raises(ValidationError, match="Seçenek sayısı"):
        text.full_clean()


@pytest.mark.parametrize(
    ("values", "field"),
    [
        ({}, None),
        ({"options": ["otobüs", "bilet"]}, "options"),
        ({"answer": 3}, "answer"),
        ({"token_index": 5}, "token_index"),
        ({"sentence_index": 1}, "token_index"),
    ],
)
def test_a_word_question_points_to_a_word_of_the_story(story, values, field):
    defaults = {"index": 0, "sentence_index": 0, "token_index": 4, "options": ["otobüs", "bilet", "durak"], "answer": 0}
    item = VocabItem(story=story, language=make_language(), **{**defaults, **values})
    if field is None:
        item.full_clean()
    else:
        with pytest.raises(ValidationError) as error:
            item.full_clean()
        assert field in error.value.message_dict
