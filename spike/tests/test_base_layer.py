import json
from pathlib import Path

import pytest

from pipeline.base_layer import build_base_layer, canonical_json

STORY = json.loads((Path(__file__).parent.parent / "stories" / "wrong-bus" / "story.json").read_text(encoding="utf-8"))


@pytest.fixture(scope="module")
def base():
    return build_base_layer(STORY)


def test_every_sentence_belongs_to_exactly_one_paragraph(base):
    listed = [index for paragraph in base["paragraphs"] for index in paragraph]
    assert listed == list(range(len(base["sentences"])))


def test_word_positions_match_the_sentence_text(base):
    for sentence in base["sentences"]:
        previous_end = 0
        for token in sentence["tokens"]:
            assert previous_end <= token["start"] < token["end"] <= len(sentence["text"])
            assert sentence["text"][token["start"] : token["end"]].strip()
            previous_end = token["end"]


def test_sentences_rebuild_the_paragraphs(base):
    rebuilt = [
        " ".join(base["sentences"][i]["text"] for i in paragraph) for paragraph in base["paragraphs"]
    ]
    assert rebuilt == STORY["paragraphs"]


def test_sample_story_respects_its_sentence_limit(base):
    assert max(len(s["tokens"]) for s in base["sentences"]) <= STORY["max_sentence_words"]


def test_output_bytes_are_stable(base):
    assert canonical_json(base) == canonical_json(build_base_layer(STORY))
    assert json.loads(canonical_json(base)) == base
