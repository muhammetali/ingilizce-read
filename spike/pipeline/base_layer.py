"""Turn a hand-written story into the base layer of a pack (text and word positions)."""

import json

from pipeline.sentences import split_sentences
from pipeline.text import normalize_text
from pipeline.tokenize import tokenize

SCHEMA_VERSION = 1


def build_base_layer(story: dict) -> dict:
    language = story["language"]
    sentences: list[dict] = []
    paragraphs: list[list[int]] = []
    for paragraph in story["paragraphs"]:
        indexes = []
        for text in split_sentences(normalize_text(paragraph), language, story["max_sentence_words"]):
            indexes.append(len(sentences))
            sentences.append(_sentence(len(sentences), text, language))
        paragraphs.append(indexes)
    return {
        "schema": SCHEMA_VERSION,
        "story_id": story["story_id"],
        "language": language,
        "level": story["level"],
        "title": normalize_text(story["title"]),
        "paragraphs": paragraphs,
        "sentences": sentences,
        "questions": [],
        "lexemes": {},
    }


def _sentence(index: int, text: str, language: str) -> dict:
    tokens = [
        # lemma, pos and lexeme are filled by the linguistic step
        {"index": t.index, "start": t.start, "end": t.end, "lemma": None, "pos": None, "lexeme": None}
        for t in tokenize(text, language)
    ]
    return {"index": index, "text": text, "tokens": tokens, "chunks": []}


def canonical_json(data: dict) -> bytes:
    """The same data always gives the same bytes, so content hashes stay stable."""
    return json.dumps(data, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")
