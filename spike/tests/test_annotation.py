from copy import deepcopy

from pipeline.annotation import build_layers, check_annotation

BASE = {
    "schema": 1,
    "story_id": "s",
    "sentences": [
        {"index": 0, "text": "Deniz gets on.", "chunks": [],
         "tokens": [{"start": 0, "end": 5}, {"start": 6, "end": 10}, {"start": 11, "end": 13}]}
    ],
    "questions": [],
    "lexemes": {"get|VERB": {}},
}

ANNOTATION = {
    "title_support": "Otobüs",
    "sentences": [
        {
            "translation": "Deniz biner.",
            "glosses": [["Deniz", "Deniz (özel ad)"], ["gets", "biner", "get on: binmek"], ["on", "üzerine"]],
            "chunks": [{"start": 1, "end": 2, "kind": "phrasal_verb", "gloss": "binmek"}],
        }
    ],
    "questions": [
        {"kind": "mcq", "prompt": "Who?", "options": ["Deniz", "Tom"], "answer": 0, "evidence": 0,
         "prompt_support": "Kim?", "options_support": ["Deniz", "Tom"], "explanation": "İlk cümle."}
    ],
    "lexeme_glosses": {"get|VERB": "almak"},
}


def codes(change=None):
    annotation = deepcopy(ANNOTATION)
    if change:
        change(annotation)
    return [problem.code for problem in check_annotation(BASE, annotation, question_count=1)]


def test_a_complete_annotation_is_clean():
    assert codes() == []


def test_a_shifted_gloss_list_is_caught():
    assert "gloss_words" in codes(lambda a: a["sentences"][0]["glosses"].pop(0))


def test_missing_and_too_long_texts_are_caught():
    assert "translation" in codes(lambda a: a["sentences"][0].update(translation=" "))
    assert "gloss_length" in codes(lambda a: a["sentences"][0]["glosses"][0].__setitem__(1, "x" * 41))
    assert "title" in codes(lambda a: a.update(title_support=""))


def test_chunks_must_stay_inside_the_sentence():
    assert "chunk" in codes(lambda a: a["sentences"][0]["chunks"][0].update(end=3))
    assert "chunk" in codes(lambda a: a["sentences"][0]["chunks"][0].update(kind="words"))


def test_chunk_texts_must_fit_the_bubble():
    chunk = lambda a: a["sentences"][0]["chunks"][0]
    assert "chunk_gloss" in codes(lambda a: chunk(a).update(gloss=" "))
    assert "chunk_gloss" in codes(lambda a: chunk(a).pop("gloss"))
    assert "chunk_gloss" in codes(lambda a: chunk(a).update(gloss="x" * 41))
    assert "chunk_note_length" in codes(lambda a: chunk(a).update(note="x" * 81))


def test_question_and_lexeme_rules():
    assert "answer" in codes(lambda a: a["questions"][0].update(answer=2))
    assert "evidence" in codes(lambda a: a["questions"][0].update(evidence=5))
    assert "options" in codes(lambda a: a["questions"][0].update(options=["Tom", "Tom"]))
    assert "question_count" in codes(lambda a: a.update(questions=[]))
    assert "lexeme_gloss" in codes(lambda a: a.update(lexeme_glosses={}))
    assert "lexeme_gloss" in codes(lambda a: a["lexeme_glosses"].update({"bus|NOUN": "otobüs"}))


def test_layers_refer_to_each_other():
    base, support = build_layers(BASE, ANNOTATION, lambda layer: f"hash-of-{len(layer['questions'])}-questions")
    assert base["sentences"][0]["chunks"] == [{"index": 0, "start_token": 1, "end_token": 2, "kind": "phrasal_verb"}]
    assert base["questions"][0]["evidence_sentence"] == 0
    assert support["base_hash"] == "hash-of-1-questions"
    assert support["sentences"][0]["tokens"][1] == {"index": 1, "gloss": "biner", "note": "get on: binmek"}
    assert support["lexemes"] == {"get|VERB": {"gloss": "almak"}}
    assert BASE["questions"] == [], "the input layer is not changed"
