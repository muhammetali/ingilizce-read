import json
from pathlib import Path
from uuid import UUID

import pytest

from apps.assessment.meanings import mean_alike
from apps.assessment.models import WrongMeanings
from apps.assessment.word_questions import QUESTION_COUNT, word_questions
from apps.content.models import Chunk, Story, TokenGloss
from apps.content.services import replace_chunks, replace_sentence
from apps.content.tests.factories import make_draft, make_story
from apps.curriculum.models import Lexeme, PartOfSpeech
from apps.curriculum.tests.factories import make_language, make_level, make_unit

ALIKE = json.loads(Path("/contracts/behaviour/meanings.json").read_text())
NOUN, VERB, ADJ, ADV, DET, PROPN = (
    getattr(PartOfSpeech, name) for name in ("NOUN", "VERB", "ADJ", "ADV", "DET", "PROPN")
)
MEANINGS = {
    "Deniz": (PROPN, "Deniz (özel ad)"),
    "the": (DET, "belirli bir şeyi gösterir"),
    "bus": (NOUN, "otobüs"),
    "ticket": (NOUN, "bilet"),
    "city": (NOUN, "şehir"),
    "driver": (NOUN, "şoför"),
    "stops": (VERB, "duruyor"),
    "sees": (VERB, "görüyor"),
    "opens": (VERB, "açıyor"),
    "red": (ADJ, "kırmızı"),
    "suddenly": (ADV, "birden"),
}


@pytest.fixture
def turkish(db):
    return make_language()


@pytest.fixture
def unit(db):
    return make_unit()


@pytest.fixture
def tell(turkish, unit):
    """A story whose words have the kinds and meanings from above."""

    def tell(*sentences, order=1, **values) -> Story:
        story = make_story(*sentences, unit=unit, order=order, **values)
        for sentence in story.sentences.all():
            explain(sentence)
        return story

    def explain(sentence):
        for token in sentence.tokens.all():
            token.pos, gloss = MEANINGS[token.text]
            if token.pos != PROPN:
                token.lexeme, _ = Lexeme.objects.get_or_create(
                    language=unit.level.language, lemma=token.text, pos=token.pos, defaults={"level": unit.level}
                )
            token.save()
            TokenGloss.objects.create(token=token, language=turkish, gloss=gloss)

    tell.explain = explain
    return tell


def asked(story, language) -> list[str]:
    return [question.token.text for question in word_questions(story, language)]


def rank(**ranks):
    for lemma, number in ranks.items():
        Lexeme.objects.filter(lemma=lemma).update(rank=number)


def test_a_question_has_the_meaning_in_the_sentence_and_two_of_other_words_of_its_kind(tell, turkish):
    story = tell("Deniz sees the red bus.", "the driver opens the bus.", "Deniz stops.", "the ticket.")
    questions = word_questions(story, turkish)
    assert len(questions) == QUESTION_COUNT
    kinds = {gloss: pos for pos, gloss in MEANINGS.values()}
    for question in questions:
        pos, gloss = MEANINGS[question.token.text]
        assert question.options[question.answer] == gloss
        assert len(set(question.options)) == 3
        assert {kinds[option] for option in question.options} == {pos}


def test_taught_words_come_first_then_the_hard_ones_then_the_rare_ones(tell, turkish, unit):
    story = tell("Deniz sees the bus.", "the driver opens the city.", "suddenly the ticket stops.")
    higher = make_level(language=unit.level.language, order=unit.level.order + 1)
    rank(bus=300, driver=900, city=500, sees=20, opens=200, stops=100)
    Lexeme.objects.filter(lemma="stops").update(level=higher)
    assert asked(story, turkish) == ["stops", "driver", "city", "bus"]
    story.target_lexemes.set(Lexeme.objects.filter(lemma="ticket"))
    assert asked(story, turkish) == ["ticket", "stops", "driver", "city"]


def test_names_and_the_small_words_are_never_asked(tell, turkish):
    story = tell("Deniz sees the bus.", "the bus stops.", "the driver opens the ticket.")
    story.target_lexemes.set(Lexeme.objects.filter(lemma="the"))
    assert not {"Deniz", "the"} & set(asked(story, turkish))


def test_an_adverb_is_asked_only_when_it_is_new(tell, turkish, unit):
    story = tell("suddenly the bus stops.", order=2)
    tell("suddenly", status=Story.Status.APPROVED)
    MEANINGS_OF_OTHERS = {"often": "sık sık", "slowly": "yavaşça"}
    neighbour = make_story("often slowly", unit=unit, order=3, status=Story.Status.PUBLISHED)
    for token in neighbour.sentences.get().tokens.all():
        token.pos = ADV
        token.lexeme = Lexeme.objects.create(language=unit.level.language, lemma=token.text, pos=ADV, level=unit.level)
        token.save()
        TokenGloss.objects.create(token=token, language=turkish, gloss=MEANINGS_OF_OTHERS[token.text])
    assert "suddenly" not in asked(story, turkish)
    story.target_lexemes.set(Lexeme.objects.filter(lemma="suddenly"))
    assert asked(story, turkish)[0] == "suddenly"


def test_the_sentence_is_the_one_where_the_word_comes_first(tell, turkish):
    story = tell("the driver sees the ticket.", "the bus stops.", "the driver opens the bus.")
    story.target_lexemes.set(Lexeme.objects.filter(lemma__in=("driver", "bus")))
    places = {
        question.token.text: (question.token.sentence.index, question.token.index)
        for question in word_questions(story, turkish)
    }
    assert places["driver"] == (0, 1)
    assert places["bus"] == (1, 1)


def test_a_word_of_a_chunk_is_not_asked_there(tell, turkish):
    """Alone it has another meaning, or none."""
    story = tell("the red bus sees the ticket.", "the driver opens the city.", "the bus stops.")
    first = story.sentences.first()
    replace_chunks(first, [Chunk(start_token=1, end_token=2, kind=Chunk.Kind.COLLOCATION)])
    story.target_lexemes.set(Lexeme.objects.filter(lemma__in=("red", "bus")))
    places = {question.token.text: question.token.sentence.index for question in word_questions(story, turkish)}
    assert "red" not in places
    assert places["bus"] == 2


def test_questions_that_are_worth_the_same_come_from_the_whole_story(tell, turkish):
    words = ("bus", "ticket", "city", "driver")
    stories = [tell(*(f"the {word}." for word in words), order=order) for order in range(1, 9)]
    assert len({tuple(asked(story, turkish)) for story in stories}) > 1


def test_a_meaning_that_could_be_right_too_is_no_wrong_answer(tell, turkish):
    story = tell("the bus sees the ticket.", "the driver opens the city.")
    TokenGloss.objects.filter(token__text="ticket").update(gloss="Otobüsler")
    for question in word_questions(story, turkish):
        if question.token.text in {"bus", "ticket"}:
            assert {"şoför", "şehir"} < set(question.options)


def test_a_short_story_borrows_wrong_answers_from_approved_stories_of_its_unit(tell, turkish):
    story = tell("the bus stops.")
    neighbour = tell("the driver sees the ticket.", order=2)
    assert asked(story, turkish) == []
    Story.objects.filter(pk=neighbour.pk).update(status=Story.Status.APPROVED)
    (question,) = word_questions(story, turkish)
    assert sorted(question.options) == ["bilet", "otobüs", "şoför"]


def test_the_same_story_always_gives_the_same_questions(tell, turkish):
    """Written down: an order that changes with the version of something would publish every story anew."""
    story = tell("the driver sees the ticket.", "the bus stops.", public_id=UUID(int=1))
    assert {question.token.text: question.options for question in word_questions(story, turkish)} == {
        "driver": ["bilet", "otobüs", "şoför"],
        "ticket": ["otobüs", "bilet", "şoför"],
        "bus": ["otobüs", "bilet", "şoför"],
    }


def test_a_person_can_choose_other_wrong_answers(tell, turkish):
    story = tell("the driver sees the ticket.", "the bus stops.")
    bus = story.sentences.get(index=1).tokens.get(index=1)
    WrongMeanings.objects.create(token=bus, language=turkish, options=["tren", "uçak"])
    options = {question.token.text: set(question.options) for question in word_questions(story, turkish)}
    assert options["bus"] == {"otobüs", "tren", "uçak"}
    # Corrected afterwards: now one of the chosen answers is right, too.
    TokenGloss.objects.filter(token=bus).update(gloss="tren")
    options = {question.token.text: set(question.options) for question in word_questions(story, turkish)}
    assert options["bus"] == {"tren", "şoför", "bilet"}


def test_chosen_answers_go_with_their_sentence(tell, turkish):
    story = tell("the driver sees the ticket.", "the bus stops.")
    sentence = story.sentences.get(index=1)
    WrongMeanings.objects.create(token=sentence.tokens.get(index=1), language=turkish, options=["tren", "uçak"])
    replace_sentence(sentence, *make_draft("the city stops.")[1:])
    tell.explain(sentence)
    assert not WrongMeanings.objects.exists()


@pytest.mark.parametrize("case", ALIKE["cases"], ids=lambda case: f"{case['one']} - {case['other']}")
def test_meanings_that_could_be_taken_for_each_other(case):
    """The app chooses the wrong answers of the review by the same rule and is tested with the same cases."""
    assert mean_alike(case["one"], case["other"]) is case["alike"], case["because"]
    assert mean_alike(case["other"], case["one"]) is case["alike"], case["because"]
