import pytest

from apps.pipeline.language.sentences import split_sentences


def split(paragraph, max_words=10):
    return split_sentences(paragraph, "en", max_words)


def test_splits_on_terminators():
    assert split("The bus is red. Is it late? Yes, it is!") == [
        "The bus is red.",
        "Is it late?",
        "Yes, it is!",
    ]


def test_abbreviations_do_not_end_a_sentence():
    assert split("Her name is Mrs. Clark. Mr. Brown is here today.") == [
        "Her name is Mrs. Clark.",
        "Mr. Brown is here today.",
    ]


@pytest.mark.parametrize(
    "paragraph",
    [
        '"Where is it?" Mia asks.',
        '"Run to the bus!" the driver says.',
        '"Oh no!" says Deniz.',
        '"This bus is wrong!" Mrs. Clark says.',
    ],
)
def test_a_quote_stays_with_who_says_it(paragraph):
    assert split(paragraph) == [paragraph]


def test_a_quote_followed_by_narration_is_split():
    assert split('"Run to the bus!" The dog runs away.') == [
        '"Run to the bus!"',
        "The dog runs away.",
    ]


def test_short_sentence_joins_the_next_one():
    assert split("Oh no! The bus is gone.") == ["Oh no! The bus is gone."]


def test_short_last_sentence_joins_the_previous_one():
    assert split("The bus is gone now. Oh no!") == ["The bus is gone now. Oh no!"]


def test_short_sentence_stays_alone_when_merging_would_be_too_long():
    assert split("Oh no! The bus is gone now.", max_words=6) == ["Oh no!", "The bus is gone now."]


def test_text_without_terminator_is_kept():
    assert split("The bus is here") == ["The bus is here"]


def test_joined_sentences_give_back_the_paragraph():
    paragraph = '"Oh no!" says Deniz. "I don\'t know this city." An old woman smiles.'
    assert " ".join(split(paragraph)) == paragraph
