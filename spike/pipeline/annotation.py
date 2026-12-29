"""Turkish annotations: check them against the base layer and turn them into pack layers.

An annotation refers to sentences and words by position. Every gloss also repeats the
word it explains, so a shifted list is caught instead of silently mislabelling words.
"""

from copy import deepcopy

from pipeline.validators import Problem

MAX_GLOSS = 40
MAX_TOKEN_NOTE = 80
MAX_SENTENCE_NOTE = 200
MAX_LEXEME_GLOSS = 60
CHUNK_KINDS = {"phrasal_verb", "idiom", "fixed_phrase"}
_TURKISH_LETTERS = set("çğıöşüÇĞİÖŞÜ")


def check_annotation(base: dict, annotation: dict, question_count: int) -> list[Problem]:
    problems: list[Problem] = []

    def fail(code: str, message: str) -> None:
        problems.append(Problem(code, "error", message))

    if not annotation.get("title_support", "").strip():
        fail("title", "the Turkish title is missing")
    if len(annotation["sentences"]) != len(base["sentences"]):
        fail("sentences", f"{len(annotation['sentences'])} annotated, story has {len(base['sentences'])}")
        return problems

    for source, note in zip(base["sentences"], annotation["sentences"]):
        where = f"sentence {source['index']}"
        words = [source["text"][t["start"] : t["end"]] for t in source["tokens"]]
        if not note.get("translation", "").strip():
            fail("translation", f"{where}: no translation")
        if len(note.get("note") or "") > MAX_SENTENCE_NOTE:
            fail("note_length", f"{where}: note is too long")
        if [entry[0] for entry in note["glosses"]] != words:
            fail("gloss_words", f"{where}: glosses are for {[e[0] for e in note['glosses']]}, words are {words}")
        for entry in note["glosses"]:
            if not entry[1].strip() or len(entry[1]) > MAX_GLOSS:
                fail("gloss_length", f"{where}: gloss of {entry[0]!r} is empty or too long")
            if len(entry) > 2 and len(entry[2]) > MAX_TOKEN_NOTE:
                fail("token_note_length", f"{where}: note of {entry[0]!r} is too long")
        previous_end = -1
        for chunk in note.get("chunks", []):
            if not (previous_end < chunk["start"] < chunk["end"] < len(words)) or chunk["kind"] not in CHUNK_KINDS:
                fail("chunk", f"{where}: chunk {chunk['start']}-{chunk['end']} is not valid")
            previous_end = chunk["end"]
            if not chunk.get("gloss", "").strip() or len(chunk["gloss"]) > MAX_GLOSS:
                fail("chunk_gloss", f"{where}: meaning of chunk {chunk['start']}-{chunk['end']} is empty or too long")
            if len(chunk.get("note") or "") > MAX_TOKEN_NOTE:
                fail("chunk_note_length", f"{where}: note of chunk {chunk['start']}-{chunk['end']} is too long")

    questions = annotation["questions"]
    if len(questions) != question_count:
        fail("question_count", f"{len(questions)} questions, expected {question_count}")
    for number, question in enumerate(questions):
        options = question["options"]
        if len(set(options)) != len(options) or len(options) != len(question["options_support"]):
            fail("options", f"question {number}: options must be distinct and all translated")
        if not 0 <= question["answer"] < len(options):
            fail("answer", f"question {number}: answer is out of range")
        if not 0 <= question["evidence"] < len(base["sentences"]):
            fail("evidence", f"question {number}: evidence sentence does not exist")
        if question["kind"] not in {"mcq", "true_false"}:
            fail("kind", f"question {number}: unknown kind {question['kind']!r}")

    glosses = annotation["lexeme_glosses"]
    for key in sorted(set(base["lexemes"]) - set(glosses)):
        fail("lexeme_gloss", f"no general meaning for {key}")
    for key in sorted(set(glosses) - set(base["lexemes"])):
        fail("lexeme_gloss", f"{key} is not a word of this story")
    for key, gloss in glosses.items():
        if not gloss.strip() or len(gloss) > MAX_LEXEME_GLOSS:
            fail("lexeme_gloss", f"meaning of {key} is empty or too long")

    turkish = " ".join(note.get("translation", "") for note in annotation["sentences"])
    if len(turkish) > 80 and not _TURKISH_LETTERS & set(turkish):
        problems.append(Problem("turkish_letters", "warning", "translations contain no Turkish letters"))
    return problems


def build_layers(base: dict, annotation: dict, base_hash_of) -> tuple[dict, dict]:
    """Return the base layer with chunks and questions, and the Turkish support layer.

    Call only after `check_annotation` reported no errors.
    """
    result = deepcopy(base)
    sentences = []
    for source, note in zip(result["sentences"], annotation["sentences"]):
        chunks = note.get("chunks", [])
        source["chunks"] = [
            {"index": i, "start_token": c["start"], "end_token": c["end"], "kind": c["kind"]} for i, c in enumerate(chunks)
        ]
        sentences.append(
            {
                "index": source["index"],
                "translation": note["translation"],
                "note": note.get("note"),
                "tokens": [
                    {"index": i, "gloss": entry[1], "note": entry[2] if len(entry) > 2 else None}
                    for i, entry in enumerate(note["glosses"])
                ],
                "chunks": [{"index": i, "gloss": c["gloss"], "note": c.get("note")} for i, c in enumerate(chunks)],
            }
        )
    result["questions"] = [
        {"index": i, "kind": q["kind"], "prompt": q["prompt"], "options": q["options"], "answer": q["answer"],
         "evidence_sentence": q["evidence"]}
        for i, q in enumerate(annotation["questions"])
    ]
    support = {
        "schema": result["schema"],
        "story_id": result["story_id"],
        "language": "tr",
        "base_hash": base_hash_of(result),
        "title": annotation["title_support"],
        "sentences": sentences,
        "questions": [
            {"index": i, "prompt": q["prompt_support"], "options": q["options_support"], "explanation": q["explanation"]}
            for i, q in enumerate(annotation["questions"])
        ],
        "vocab_items": [],  # generated at publish time, in a later phase
        "lexemes": {key: {"gloss": gloss} for key, gloss in annotation["lexeme_glosses"].items()},
    }
    return result, support
