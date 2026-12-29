import json
import re
import shutil

import pytest
from django.core.exceptions import ValidationError
from django.core.management import call_command

from apps.curriculum.models import Course, GrammarTopic, GrammarTopicText, Language, Level, LevelText
from apps.curriculum.services import SEED_DIR, seed_curriculum

pytestmark = pytest.mark.django_db
MODELS = (Language, Course, Level, LevelText, GrammarTopic, GrammarTopicText)


def counts():
    return [model.objects.count() for model in MODELS]


def test_the_first_course_gets_its_levels_and_topics():
    seed_curriculum()
    assert counts() == [2, 1, 4, 4, 50, 50]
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
