import json
from pathlib import Path

import pytest

from pipeline.base_layer import build_base_layer
from pipeline.linguistics import Parsed, analyze, lemma_and_pos, lexeme_key, load_parser
from language.tokenize import tokenize

STORY = json.loads((Path(__file__).parent.parent / "stories" / "wrong-bus" / "story.json").read_text(encoding="utf-8"))


def test_the_first_overlapping_parser_token_wins():
    # "don't" is one word for us and "do" + "n't" for the parser
    parsed = [Parsed(0, 2, "do", "AUX"), Parsed(2, 5, "not", "PART")]
    assert lemma_and_pos(0, 5, parsed) == ("do", "AUX")


def test_lemmas_are_lowercased_except_names_and_the_pronoun_i():
    assert lemma_and_pos(0, 3, [Parsed(0, 3, "The", "DET")]) == ("the", "DET")
    assert lemma_and_pos(0, 3, [Parsed(0, 3, "Tom", "PROPN")]) == ("Tom", "PROPN")
    assert lemma_and_pos(0, 1, [Parsed(0, 1, "I", "PRON")]) == ("I", "PRON")


def test_names_and_digit_numbers_are_not_vocabulary():
    assert lexeme_key("Deniz", "PROPN") is None
    assert lexeme_key("8:30", "NUM") is None
    assert lexeme_key("three", "NUM") == "three|NUM"


def test_a_word_nothing_covers_is_an_error():
    with pytest.raises(ValueError):
        lemma_and_pos(5, 8, [Parsed(0, 3, "bus", "NOUN")])


@pytest.fixture(scope="module")
def parse():
    return load_parser()


@pytest.mark.parametrize(
    ("text", "word", "lemma", "pos"),
    [
        ("I don't know this city.", "don't", "do", "AUX"),
        ("This is Tom's bus.", "Tom's", "Tom", "PROPN"),
        ("I'm late for work.", "I'm", "I", "PRON"),
        ("Deniz gets on the bus.", "gets", "get", "VERB"),
        ("She looks at the buses.", "buses", "bus", "NOUN"),
        ("Her name is Mrs. Clark.", "Mrs", "Mrs", "PROPN"),
    ],
)
def test_real_model_on_the_forms_learners_tap(parse, text, word, lemma, pos):
    token = next(t for t in tokenize(text, "en") if t.text == word)
    assert lemma_and_pos(token.start, token.end, parse(text)) == (lemma, pos)


def test_every_word_of_the_sample_story_is_described(parse):
    base = analyze(build_base_layer(STORY), parse)
    for sentence in base["sentences"]:
        for token in sentence["tokens"]:
            assert token["lemma"] and token["pos"]
            assert token["lexeme"] is None or token["lexeme"] in base["lexemes"]
    assert build_base_layer(STORY)["lexemes"] == {}


def fake_parser(tags):
    """A parser that answers from a table of word -> part of speech."""

    def parse(text):
        return [Parsed(t.start, t.end, t.text, tags.get((text, t.text), tags.get(t.text, "NOUN"))) for t in tokenize(text, "en")]

    return parse


def test_a_name_missed_at_the_start_of_a_sentence_is_still_a_name():
    story = {"story_id": "s", "language": "en", "level": "A1", "title": "T", "max_sentence_words": 10,
             "paragraphs": ["Deniz gets on the bus. This is Deniz. Bus Street is here."]}
    tags = {("This is Deniz.", "Deniz"): "PROPN", ("Bus Street is here.", "Bus"): "PROPN"}
    base = analyze(build_base_layer(story), fake_parser(tags))
    first, _, third = base["sentences"]
    assert (first["tokens"][0]["pos"], first["tokens"][0]["lexeme"]) == ("PROPN", None)
    # "bus" is also written in lowercase, so the capitalized one keeps what the parser said
    assert first["tokens"][-1]["lexeme"] == "bus|NOUN"
    assert third["tokens"][0]["pos"] == "PROPN"
    assert "deniz|NOUN" not in base["lexemes"]
