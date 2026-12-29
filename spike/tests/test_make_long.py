from build_content import content_hash
from make_long import repeat_pack
from pipeline.base_layer import canonical_json

BASE = {
    "story_id": "a",
    "title": "T",
    "level": "A2",
    "paragraphs": [[0], [1]],
    "questions": [{"index": 0}],
    "sentences": [{"index": 0, "text": "One."}, {"index": 1, "text": "Two."}],
}
SUPPORT = {
    "story_id": "a",
    "title": "B",
    "base_hash": "old",
    "questions": [{"index": 0}],
    "sentences": [{"index": 0, "translation": "Bir."}, {"index": 1, "translation": "İki."}],
}


def test_repeated_story_keeps_indexes_and_layers_consistent():
    base, support = repeat_pack(BASE, SUPPORT, 3)
    assert [s["index"] for s in base["sentences"]] == [0, 1, 2, 3, 4, 5]
    assert [s["index"] for s in support["sentences"]] == [0, 1, 2, 3, 4, 5]
    assert base["paragraphs"] == [[0], [1], [2], [3], [4], [5]]
    assert [s["translation"] for s in support["sentences"][2:4]] == ["Bir.", "İki."]
    assert support["base_hash"] == content_hash(canonical_json(base))
    assert base["story_id"] != "a" and support["story_id"] == base["story_id"]
    assert base["questions"] == [] == support["questions"]


def test_the_source_pack_is_not_changed():
    repeat_pack(BASE, SUPPORT, 2)
    assert BASE["sentences"][0]["index"] == 0 and len(BASE["sentences"]) == 2
    assert SUPPORT["base_hash"] == "old"
