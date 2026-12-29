"""Repeat a built story into a long one, to try scrolling and smoothness on a phone.

A trial aid only: it is not a story and skips the level checks on purpose.
Run after build_content.py, then: python narrate.py long-story
"""

from build_content import OUT_DIR, content_hash, read_json
from pipeline.base_layer import canonical_json

SOURCE = "missing-keys"
TIMES = 4  # 162 words -> about 650
LONG_ID = "00000000-0000-4000-8000-00000000106e"


def repeat_pack(base: dict, support: dict, times: int) -> tuple[dict, dict]:
    count = len(base["sentences"])
    offsets = [round_number * count for round_number in range(times)]

    def repeated(sentences: list[dict]) -> list[dict]:
        return [{**s, "index": s["index"] + offset} for offset in offsets for s in sentences]

    long_base = {
        **base,
        "story_id": LONG_ID,
        "title": "A Long Story",
        "paragraphs": [[i + offset for i in paragraph] for offset in offsets for paragraph in base["paragraphs"]],
        "sentences": repeated(base["sentences"]),
        "questions": [],
    }
    long_support = {
        **support,
        "story_id": LONG_ID,
        "title": "Uzun metin denemesi",
        "base_hash": content_hash(canonical_json(long_base)),
        "sentences": repeated(support["sentences"]),
        "questions": [],
    }
    return long_base, long_support


def main() -> None:
    source = OUT_DIR / SOURCE
    base, support = repeat_pack(read_json(source / "base.json"), read_json(source / "support-tr.json"), TIMES)
    out = OUT_DIR / "long-story"
    out.mkdir(parents=True, exist_ok=True)
    (out / "base.json").write_bytes(canonical_json(base))
    (out / "support-tr.json").write_bytes(canonical_json(support))
    print(f"long-story: {len(base['sentences'])} sentences, {sum(len(s['tokens']) for s in base['sentences'])} words")


if __name__ == "__main__":
    main()
