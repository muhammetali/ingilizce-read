"""Every story in the folder must stay publishable: a change to the text or the
word splitting that breaks an annotation is caught here."""

import pytest

from build_content import STORIES_DIR, build_story
from pipeline.linguistics import load_parser

STORIES = sorted(p for p in STORIES_DIR.iterdir() if p.is_dir())


@pytest.fixture(scope="module")
def parse():
    return load_parser()


def test_there_is_at_least_one_story_per_first_level(parse):
    levels = {build_story(folder, parse)[0]["level"] for folder in STORIES}
    assert {"A1", "A2"} <= levels


@pytest.mark.parametrize("folder", STORIES, ids=lambda p: p.name)
def test_story_and_annotation_have_no_problems(folder, parse):
    base, support, problems = build_story(folder, parse)
    assert problems == []
    assert len(support["sentences"]) == len(base["sentences"])
