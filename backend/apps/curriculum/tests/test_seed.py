import json
import re
import shutil

import pytest
from django.core.exceptions import ValidationError
from django.core.management import call_command

from apps.curriculum.models import (
    BannedTerm,
    Course,
    GrammarTopic,
    GrammarTopicText,
    Language,
    Level,
    LevelText,
    Lexeme,
)
from apps.curriculum.services import SEED_DIR, seed_curriculum

pytestmark = pytest.mark.django_db
MODELS = (Language, Course, Level, LevelText, GrammarTopic, GrammarTopicText, Lexeme, BannedTerm)


def counts():
    return [model.objects.count() for model in MODELS]


def test_the_first_course_gets_its_levels_and_topics():
    seed_curriculum()
    assert counts()[:6] == [2, 1, 4, 4, 50, 50]
    assert list(Level.objects.values_list("code", flat=True)) == ["A1", "A2", "B1", "B2"]


def test_running_the_command_again_adds_nothing(capsys):
    call_command("seed_curriculum")
    before = counts()
    capsys.readouterr()
    call_command("seed_curriculum")
    assert counts() == before
    assert capsys.readouterr().out == "Nothing to add.\n"


def test_a_change_made_in_the_admin_panel_survives():
    seed_curriculum()
    Level.objects.filter(code="A1").update(max_words=140)
    GrammarTopicText.objects.filter(topic__code="can").update(title="Edited")
    seed_curriculum()
    assert Level.objects.get(code="A1").max_words == 140
    assert GrammarTopicText.objects.get(topic__code="can").title == "Edited"


def test_a_missing_record_comes_back():
    seed_curriculum()
    GrammarTopic.objects.get(code="can").delete()
    assert seed_curriculum() == {"GrammarTopic": 1, "GrammarTopicText": 1}


def test_the_basic_words_belong_to_the_first_level():
    seed_curriculum()
    words = Lexeme.objects.filter(lemma__in=("Monday", "seven", "she", "because"))
    assert {(word.key, word.level.code, word.source) for word in words} == {
        (key, "A1", Lexeme.BASIC) for key in ("Monday|NOUN", "seven|NUM", "she|PRON", "because|SCONJ")
    }


def test_a_word_that_a_story_brought_gets_its_level_and_a_graded_one_keeps_it():
    seed_curriculum()
    Lexeme.objects.filter(lemma="seven").update(level=None, source=Lexeme.FROM_STORY)
    Lexeme.objects.filter(lemma="eight").update(level=Level.objects.get(code="B1"), source="manual")
    assert seed_curriculum() == {"Lexeme": 1}
    assert Lexeme.objects.get(lemma="seven").level.code == "A1"
    assert Lexeme.objects.get(lemma="eight").level.code == "B1"


def test_a_banned_term_that_was_switched_off_stays_off():
    seed_curriculum()
    BannedTerm.objects.filter(term="fat").update(is_active=False)
    assert seed_curriculum() == {}
    assert not BannedTerm.objects.get(term="fat").is_active


def test_no_basic_word_is_banned():
    seed_curriculum()
    assert not Lexeme.objects.filter(lemma__in=BannedTerm.objects.values("term")).exists()


def test_a_wrong_value_stops_the_seed_and_leaves_nothing_behind(tmp_path):
    folder = tmp_path / "seed"
    shutil.copytree(SEED_DIR, folder)
    file = next(folder.glob("*/grammar.json"))
    topics = json.loads(file.read_text())
    next(iter(topics[-1]["texts"].values()))["explanation"] = "x" * 301
    file.write_text(json.dumps(topics))
    with pytest.raises(ValidationError):
        seed_curriculum(folder)
    assert counts() == [0] * len(MODELS)


def test_the_sample_of_a_level_follows_the_rules_of_the_level():
    seed_curriculum()
    for level in Level.objects.all():
        lengths = [len(sentence.split()) for sentence in re.split(r"(?<=[.!?])\s+", level.sample_text)]
        assert max(lengths) <= level.max_sentence_words, level
        assert sum(lengths) / len(lengths) <= level.max_avg_sentence_words, level
