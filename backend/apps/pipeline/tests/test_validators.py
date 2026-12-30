"""Every check with a story that passes and one that does not. No database: the checks ask none."""

from copy import copy
from decimal import Decimal

import pytest

from apps.content.models import Token
from apps.curriculum.models import GrammarTopic, Language, Level, Lexeme
from apps.pipeline.language.tokenize import tokenize
from apps.pipeline.providers.base import ParsedToken
from apps.pipeline.validators import CHECKS, CheckedSentence, Severity, Subject, check

LOW, HIGH = (
    Level(
        pk=order,
        code=f"L{order}",
        order=order,
        min_words=3,
        max_words=12,
        max_sentence_words=6,
        max_avg_sentence_words=Decimal(5),
        max_new_lexemes=1,
        min_known_ratio=Decimal("0.75"),
    )
    for order in (1, 2)
)
DIGITS = copy(LOW)
DIGITS.digits_allowed = True
ACCENTED = Language(name="Accented", extra_letters="öü")
NAMES = {"Tom", "Mia", "Sam", "Ben", "Amy", "Joe", "Sue", "Mrs"}


def lexeme(lemma, level=LOW):
    return Lexeme(pk=sum(ord(c) * 131**i for i, c in enumerate(lemma)) + 1, lemma=lemma, pos="NOUN", level=level)


def subject(*texts, hard=(), unknown=(), parsed=(), **values):
    """A story of the low level in which every word is easy, but for the ones that are named."""

    def word(span):
        lemma = span.text.lower()
        if span.text in NAMES:
            return Token(text=span.text, lemma=span.text, pos="PROPN")
        if lemma.isdigit():
            return Token(text=span.text, lemma=lemma, pos="NUM")
        level = HIGH if lemma in hard else None if lemma in unknown else LOW
        return Token(text=span.text, lemma=lemma, pos="NOUN", lexeme=lexeme(lemma, level))

    sentences = [
        CheckedSentence(i, text, [word(s) for s in tokenize(text, "en")], parsed) for i, text in enumerate(texts)
    ]
    defaults = {"level": LOW, "language_code": "en", "targets": [], "banned_terms": frozenset(), "topics": {}}
    return Subject(**{**defaults, "sentences": sentences, **values})


def found(code, story):
    return [issue for issue in check(story).issues if issue.code == code]


def test_a_good_story_has_no_issues():
    result = check(subject("Tom sees a bus.", "The bus is red."))
    assert (result.issues, result.passed) == ([], True)
    assert result.metrics == {
        "words": 8,
        "sentences": 2,
        "avg_sentence_words": 4,
        "known_ratio": 1,
        "above_level": {},
        "unknown_level": [],
        "names": ["Tom"],
    }


LONG = "A bus and a car and a cat."  # 8 words
BAD = [
    ("length", Severity.ERROR, None, subject("A bus.")),
    ("length", Severity.ERROR, None, subject(*["A red bus stops here now."] * 3)),
    ("sentence_length", Severity.ERROR, 1, subject("A bus.", LONG)),
    ("avg_sentence_length", Severity.WARNING, None, subject("A red bus stops here now.")),
    ("coverage", Severity.ERROR, None, subject("The driver parks a bus.", hard=("driver", "parks"))),
    ("coverage", Severity.ERROR, None, subject("The driver parks a bus.", unknown=("driver", "parks"))),
    ("new_lexemes", Severity.ERROR, None, subject("The driver parks a bus.", hard=("driver", "parks"))),
    ("unknown_lexeme", Severity.WARNING, None, subject("The driver has a bus.", unknown=("driver",))),
    ("target_usage", Severity.WARNING, None, subject("The driver has a bus.", targets=[lexeme("driver")])),
    ("proper_names", Severity.WARNING, None, subject("Tom Mia Sam Ben.", "Amy Joe Sue Tom.")),
    ("charset", Severity.ERROR, 0, subject("A bus  stops.")),
    ("charset", Severity.ERROR, 0, subject("A “red” bus.")),
    ("charset", Severity.ERROR, 1, subject("A bus stops.", "A bus 🚌 stops.")),
    ("digits", Severity.WARNING, 0, subject("Bus 3 stops here.")),
    ("banned_terms", Severity.ERROR, 0, subject("A Gun is here.", banned_terms=frozenset({"gun"}))),
    ("duplicate_sentence", Severity.WARNING, 1, subject("A bus stops.", "A bus stops.")),
    ("question_words", Severity.WARNING, None, subject("A bus stops.", question_words=[("garage", HIGH)])),
    ("question_words", Severity.WARNING, None, subject("A bus stops.", question_words=[("garage", None)])),
    ("support_letters", Severity.WARNING, None, subject("A bus stops.", translations=[(ACCENTED, "o " * 50)])),
]


@pytest.mark.parametrize(
    ("code", "severity", "index", "story"), BAD, ids=lambda value: value if isinstance(value, str) else ""
)
def test_a_bad_story_is_found_out(code, severity, index, story):
    [issue] = found(code, story)
    assert (issue.severity, issue.sentence_index) == (severity, index)
    assert check(story).passed == all(issue.severity == Severity.WARNING for issue in check(story).issues)


GOOD = [
    ("new_lexemes", subject("The driver has a bus.", hard=("driver",))),
    ("coverage", subject("The driver has a bus.", hard=("driver",))),
    ("coverage", subject("Bus 3 stops, Tom.")),  # names and digits do not count
    ("target_usage", subject("The driver sees a driver.", targets=[lexeme("driver")])),
    ("proper_names", subject("Mrs Mia Sam Ben.", "Amy Joe Sue Mia.")),  # a title is no name
    ("digits", subject("Bus three stops here.")),
    ("digits", subject("Bus 3 stops here.", level=DIGITS)),
    ("banned_terms", subject("A gun is here.")),
    ("duplicate_sentence", subject("A bus stops.", "The bus stops.")),
    ("question_words", subject("A bus stops.", question_words=[("bus", HIGH), ("car", LOW)])),
    ("support_letters", subject("A bus stops.", translations=[(ACCENTED, "o " * 50 + "Ö")])),
    ("support_letters", subject("A bus stops.", translations=[(ACCENTED, "o " * 49)])),  # too short to tell
    ("support_letters", subject("A bus stops.", translations=[(Language(name="Plain"), "o " * 50)])),
]


@pytest.mark.parametrize(("code", "story"), GOOD, ids=lambda value: value if isinstance(value, str) else "")
def test_what_is_allowed_is_left_alone(code, story):
    assert found(code, story) == []


def test_a_word_that_the_story_teaches_counts_as_known():
    story = subject("The driver parks a bus.", hard=("driver", "parks"), targets=[lexeme("driver"), lexeme("parks")])
    assert check(story).metrics["known_ratio"] == 1
    assert found("coverage", story) == []


def test_the_message_names_the_words_and_their_levels():
    [issue] = found("coverage", subject("The driver parks a bus.", hard=("driver",), unknown=("parks",)))
    assert issue.message == "Bilinen kelime oranı %60,0; en az %75,0 olmalı. Bilinmeyen: driver (L2), parks (?)."


@pytest.fixture
def past():
    """ "Tom took it" for the parser."""
    return [
        ParsedToken(0, 3, "Tom", "Tom", "PROPN", "NNP", "nsubj", 1),
        ParsedToken(4, 8, "took", "take", "VERB", "VBD", "ROOT", 1),
    ]


@pytest.mark.parametrize(("intro_level", "count"), [(LOW, 0), (HIGH, 1)])
def test_grammar_of_a_higher_level_is_an_error(past, intro_level, count):
    topic = GrammarTopic(code="past-simple", title="Past simple", intro_level=intro_level)
    issues = found("grammar", subject("Tom took it.", parsed=past, topics={"past-simple": topic}))
    assert [(issue.severity, issue.sentence_index) for issue in issues] == [(Severity.ERROR, 0)] * count
    if issues:
        assert issues[0].message == "“took”: Past simple (past-simple) L2 seviyesinde açılıyor."


def test_every_check_has_an_example():
    names = {look.__name__ for look in CHECKS}
    assert names == {code for code, *_ in BAD} | {"grammar"}
