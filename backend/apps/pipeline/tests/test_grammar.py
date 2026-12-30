"""The structures that are looked for, each in sentences that have it and in sentences that only look like it."""

import json

import pytest

from apps.curriculum.services import SEED_DIR
from apps.pipeline.language.grammar import grammar_uses

HAS = [
    ("Tom walked home.", "past-simple"),
    ("Did you try the door?", "past-simple"),
    ("She didn't see the bus.", "past-simple"),
    ("She had a small cat.", "past-simple"),
    ("She was happy.", "be-past"),
    ("There were two cats in the garden.", "be-past"),
    ("She has eaten her lunch.", "present-perfect-basic"),
    ("I haven't seen the keys.", "present-perfect-basic"),
    ("She has been waiting for an hour.", "present-perfect-continuous"),
    ("He had left early.", "past-perfect"),
    ("The bus was painted by Tom.", "passive-simple"),
    ("The letters are written by children.", "passive-simple"),
    ("She will come tomorrow.", "will-future"),
    ("I'll help you.", "will-future"),
    ("She won't go.", "will-future"),
    ("She is going to eat.", "going-to"),
    ("You must stop.", "obligation-advice"),
    ("You should rest.", "obligation-advice"),
    ("I have to go.", "obligation-advice"),
    ("He might come.", "modals-deduction"),
    ("He could be at home.", "modals-deduction"),
    ("You should have told me.", "past-modals"),
    ("This bus is faster than that one.", "comparatives-superlatives"),
    ("It is the best cake.", "comparatives-superlatives"),
    ("She is more careful today.", "comparatives-superlatives"),
    ("If it rains, I will stay home.", "first-conditional"),
    ("If I were you, I would go.", "second-conditional"),
    ("If I had known, I would have come.", "third-conditional"),
    ("The man who lives here is kind.", "relative-clauses-defining"),
    ("The cake that Tom made is good.", "relative-clauses-defining"),
    ("She is waiting for the bus.", "present-continuous"),
    ("He was reading a book.", "past-continuous"),
    ("She used to live here.", "used-to"),
    ("Has she got a dog?", "have-got"),
]
HAS_NOT = [
    ("Tom walks home.", "past-simple"),
    ("Has she got a dog?", "past-simple"),
    ("She has eaten her lunch.", "past-simple"),
    ("She used to live here.", "past-simple"),
    ("She is happy.", "be-past"),
    ("He was reading a book.", "be-past"),
    ("She has a small cat.", "present-perfect-basic"),
    ("Has she got a dog?", "present-perfect-basic"),
    ("She had a small cat.", "past-perfect"),
    ("The bus is red.", "passive-simple"),
    ("She got lost.", "passive-simple"),
    ("She can come tomorrow.", "will-future"),
    ("She is going to the shop.", "going-to"),
    ("She has a cat.", "obligation-advice"),
    ("You can stop.", "obligation-advice"),
    ("I like May.", "modals-deduction"),
    ("I want more tea.", "comparatives-superlatives"),
    ("The bus is fast.", "comparatives-superlatives"),
    ("She asks if the bus is late.", "first-conditional"),
    ("When it rains, I stay home.", "first-conditional"),
    ("If it rains, I will stay home.", "second-conditional"),
    ("Who lives here?", "relative-clauses-defining"),
    ("Reading is fun.", "present-continuous"),
    ("She is waiting for the bus.", "past-continuous"),
    ("She uses the bus.", "used-to"),
]
UNSURE = [
    ("The door is closed.", "passive-simple"),
    ("Could you help me?", "modals-deduction"),
    ("May I sit here?", "modals-deduction"),
    ("She could swim well.", "modals-deduction"),
    ("The bus is faster today.", "comparatives-superlatives"),
    ("The man who lives here is kind.", "relative-clauses-defining"),
]


@pytest.fixture(scope="module")
def uses():
    from apps.pipeline.providers.spacy_parser import SpacyParser

    def find(text):
        [parsed] = SpacyParser().parse([text], "en")
        return {use.topic: use for use in grammar_uses(parsed, "en")}

    return find


@pytest.mark.worker
@pytest.mark.parametrize(("text", "topic"), HAS)
def test_a_structure_is_found(uses, text, topic):
    assert topic in uses(text)


@pytest.mark.worker
@pytest.mark.parametrize(("text", "topic"), HAS_NOT)
def test_what_only_looks_like_it_is_left_alone(uses, text, topic):
    assert topic not in uses(text)


@pytest.mark.worker
@pytest.mark.parametrize(("text", "topic"), UNSURE)
def test_what_is_often_something_else_is_not_certain(uses, text, topic):
    assert not uses(text)[topic].is_certain


@pytest.mark.worker
def test_the_words_that_show_the_structure_are_named(uses):
    assert uses("The bus was painted by Tom.")["passive-simple"] == ("passive-simple", "was painted", True)
    assert uses("She has eaten her lunch.")["present-perfect-basic"].words == "has eaten"


def test_every_structure_is_a_topic_of_the_curriculum():
    topics = {entry["code"] for entry in json.loads((SEED_DIR / "en" / "grammar.json").read_text())}
    assert {topic for _, topic in HAS} <= topics


def test_a_language_without_rules_is_an_error():
    with pytest.raises(ValueError, match="no grammar rules"):
        grammar_uses([], "xx")
