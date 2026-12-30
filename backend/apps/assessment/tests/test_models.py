import pytest
from django.core.exceptions import ValidationError

from apps.assessment.models import Question, QuestionText, WrongMeanings
from apps.content.models import TokenGloss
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


@pytest.mark.parametrize("options", [["bilet"], ["bilet", "durak", "yol"], ["bilet", "bilet"], ["bilet", "otobüse"]])
def test_wrong_meanings_are_two_and_really_wrong(story, options):
    bus = story.sentences.get().tokens.get(index=4)
    turkish = make_language()
    TokenGloss.objects.create(token=bus, language=turkish, gloss="otobüs")
    WrongMeanings(token=bus, language=turkish, options=["bilet", "durak"]).full_clean()
    with pytest.raises(ValidationError) as error:
        WrongMeanings(token=bus, language=turkish, options=options).full_clean()
    assert "options" in error.value.message_dict
