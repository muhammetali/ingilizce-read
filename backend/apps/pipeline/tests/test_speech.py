import pytest

from apps.pipeline.language.rules import rules_of
from apps.pipeline.language.speech import respell, speech_form, speech_text


@pytest.mark.parametrize(
    ("shown", "spoken"),
    [
        ("Her name is Mrs. Clark.", "Her name is Mrs Clark."),
        ("Mr. Brown and Dr. Lee are here.", "Mr Brown and Dr Lee are here."),
        ("It is 8:30, and she is late.", "It is 8 30, and she is late."),
        ("Come at 8:00.", "Come at 8 o'clock."),
        ("The bus is at 9:05.", "The bus is at 9 oh 5."),
        ("It costs 2.5 pounds.", "It costs 2.5 pounds."),
        ("She is a Dr.", "She is a Dr."),
    ],
)
def test_a_voice_gets_the_text_without_what_would_make_it_stumble(shown, spoken):
    assert speech_form(shown, "en") == spoken


@pytest.mark.parametrize(
    ("words", "tags", "respelled"),
    [
        ("He read it", "PRP VBD PRP", ["", "red", ""]),
        ("I read it", "PRP VBP PRP", ["", "", ""]),
        ("Close the door", "VB DT NN", ["cloze", "", ""]),
        ("It is close", "PRP VBZ JJ", ["", "", ""]),
        ("I used to live here", "PRP VBD TO VB RB", ["", "yoost", "", "liv", ""]),
        ("I used a pen", "PRP VBD DT NN", ["", "", "", ""]),
        ("We used", "PRP VBD", ["", ""]),
    ],
)
def test_a_word_with_two_sounds_is_written_the_way_it_sounds_here(words, tags, respelled):
    assert respell(words.split(), tags.split(), "en") == respelled


def test_only_the_respelled_words_of_a_text_change():
    text = '"Close it," Mrs. Lee said and read on.'
    places = [(1, 6, "cloze"), (text.index("read"), text.index("read") + 4, "red")]
    assert speech_text(text, places, "en") == '"cloze it," Mrs Lee said and red on.'
    assert speech_text(text, [], "en") == '"Close it," Mrs Lee said and read on.'


def test_no_rule_hides_another_one():
    rules = rules_of("en").respellings
    keys = [(rule.word, tag, rule.before) for rule in rules for tag in rule.tags]
    assert len(set(keys)) == len(keys)
    assert all(rule.word == rule.word.lower() and rule.spoken_as != rule.word for rule in rules)
