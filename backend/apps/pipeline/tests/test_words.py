import json

import pytest

from apps.curriculum.services import SEED_DIR
from apps.pipeline.language.rules import rules_of
from apps.pipeline.language.tokenize import tokenize
from apps.pipeline.language.words import word_forms
from apps.pipeline.providers.base import ParsedToken
from apps.pipeline.samples import load_samples


def piece(text, word, lemma, pos, **values):
    start = text.index(word)
    return ParsedToken(start, start + len(word), word, lemma, pos, **values)


def forms(text, *pieces):
    [found] = word_forms([(tokenize(text, "en"), pieces)], "en")
    return found


def test_a_word_takes_the_first_piece_that_overlaps_it():
    text = "don't"
    [form] = forms(text, piece(text, "do", "do", "AUX"), piece(text, "n't", "not", "PART", tag="RB"))
    assert form == ("do", "AUX", True)


def test_base_forms_are_small_except_names_and_the_pronoun_i():
    text = "The Tom I"
    found = forms(
        text, piece(text, "The", "The", "DET"), piece(text, "Tom", "Tom", "PROPN"), piece(text, "I", "I", "PRON")
    )
    assert [form.lemma for form in found] == ["the", "Tom", "I"]


@pytest.mark.parametrize(
    ("text", "lemma", "pos", "expected"),
    [
        ("Monday", "Monday", "PROPN", ("Monday", "NOUN")),
        ("Fridays", "Friday", "PROPN", ("Friday", "NOUN")),
        ("Turkish", "turkish", "ADJ", ("Turkish", "ADJ")),
        ("May", "May", "PROPN", ("May", "NOUN")),
        ("May", "may", "AUX", ("may", "AUX")),
    ],
)
def test_days_months_and_languages_are_words_to_learn(text, lemma, pos, expected):
    [form] = forms(text, piece(text, text, lemma, pos))
    assert form[:2] == expected


def test_the_capital_words_of_the_basic_list_are_known_as_such():
    words = json.loads((SEED_DIR / "en" / "words.json").read_text())
    capital = {lemma for entry in words for lemma in entry["lemmas"] if not lemma.islower()}
    assert capital == rules_of("en").capital_words


def test_the_owner_ending_makes_no_contraction():
    text = "cat's"
    [form] = forms(text, piece(text, "cat", "cat", "NOUN"), piece(text, "'s", "'s", "PART", tag="POS"))
    assert form == ("cat", "NOUN", False)


def test_a_word_that_the_parser_does_not_have_is_an_error():
    with pytest.raises(ValueError, match="nothing for 'bus'"):
        forms("The bus", ParsedToken(0, 3, "The", "the", "DET"))


def parsed_as(tags):
    """Sentences whose words have the given part of speech; other words are nouns."""

    def parse(text):
        spans = tokenize(text, "en")
        return spans, [
            ParsedToken(s.start, s.end, s.text, s.text, tags.get((text, s.text), tags.get(s.text, "NOUN")))
            for s in spans
        ]

    return parse


def test_a_name_that_was_missed_at_the_start_of_a_sentence_is_still_a_name():
    parse = parsed_as({("This is Deniz.", "Deniz"): "PROPN", ("Bus Street is here.", "Bus"): "PROPN"})
    texts = ["Deniz gets on the bus.", "This is Deniz.", "Bus Street is here."]
    first, _, third = word_forms([parse(text) for text in texts], "en")
    assert (first[0].lemma, first[0].pos) == ("Deniz", "PROPN")
    # "bus" is also written small, so the capitalized one keeps what the parser said and changes no other.
    assert (first[4].lemma, first[4].pos) == ("bus", "NOUN")
    assert third[0].pos == "PROPN"


def test_a_name_with_the_owner_ending_is_the_same_name():
    first, second = "Deniz's bus is here.", "This is Deniz."
    parse = parsed_as({"Deniz": "PROPN"})
    spans, parsed = parse(first)
    ending = [ParsedToken(0, 5, "Deniz", "deniz", "NOUN"), ParsedToken(5, 7, "'s", "'s", "PART", tag="POS")]
    [[owner, *_], _] = word_forms([(spans, ending + parsed[1:]), parse(second)], "en")
    assert owner == ("Deniz", "PROPN", False)


# With the real model


@pytest.fixture(scope="module")
def parse():
    from apps.pipeline.providers.spacy_parser import SpacyParser

    return lambda *texts: SpacyParser().parse(texts, "en")


@pytest.mark.worker
@pytest.mark.parametrize(
    ("text", "word", "form"),
    [
        ("I don't know this city.", "don't", ("do", "AUX", True)),
        ("This is Tom's bus.", "Tom's", ("Tom", "PROPN", False)),
        ("The cat's bed is small.", "cat's", ("cat", "NOUN", False)),
        ("I'm late for work.", "I'm", ("I", "PRON", True)),
        ("Deniz gets on the bus.", "gets", ("get", "VERB", False)),
        ("She looks at the buses.", "buses", ("bus", "NOUN", False)),
        ("Her name is Mrs. Clark.", "Mrs", ("Mrs", "PROPN", False)),
        ("She has two T-shirts.", "T-shirts", ("t-shirt", "NOUN", False)),
        ("This is a well-known city.", "well-known", ("well-known", "ADJ", False)),
        ("She is twenty-one today.", "twenty-one", ("twenty-one", "NUM", False)),
        ("She works on Monday.", "Monday", ("Monday", "NOUN", False)),
        ("He speaks Turkish.", "Turkish", ("Turkish", "ADJ", False)),
        ("She learns English.", "English", ("English", "NOUN", False)),
        ("May I come in?", "May", ("may", "AUX", False)),
    ],
)
def test_the_words_that_learners_tap(parse, text, word, form):
    spans = tokenize(text, "en")
    [found] = word_forms(list(zip([spans], parse(text), strict=True)), "en")
    assert found[[span.text for span in spans].index(word)] == form


@pytest.mark.worker
@pytest.mark.parametrize("sample", load_samples(), ids=lambda sample: sample.story["title"])
def test_the_samples_say_what_the_real_parser_says(parse, sample):
    for known in (sample.words, sample.question_words):
        texts = [text for text, _ in known]
        found = word_forms(list(zip([tokenize(text, "en") for text in texts], parse(*texts), strict=True)), "en")
        assert [[[form.lemma, form.pos] for form in sentence] for sentence in found] == [forms for _, forms in known]


@pytest.mark.worker
@pytest.mark.parametrize(
    "text",
    [
        "He and I have three.",
        "This is mine, and that is hers.",
        "She sees me, us and them on the first Sunday in May.",
        "Where are you? I can not do it now.",
        "Yes, there is something under my hundred and first.",
    ],
)
def test_the_basic_list_has_the_base_forms_that_the_parser_gives(parse, text):
    words = json.loads((SEED_DIR / "en" / "words.json").read_text())
    listed = {lemma for entry in words for lemma in entry["lemmas"]} | {"see"}
    [found] = word_forms(list(zip([tokenize(text, "en")], parse(text), strict=True)), "en")
    assert [form.lemma for form in found if form.lemma not in listed] == []


@pytest.mark.worker
def test_the_parser_tells_the_grammar(parse):
    [[_, took, _, bus, _]] = parse("Tom took the bus.")
    assert (took.tag, took.features["Tense"], took.dep) == ("VBD", "Past", "ROOT")
    assert (bus.dep, bus.head) == ("dobj", 1)
