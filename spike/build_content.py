"""Turn every story in stories/ into pack layers: out/<name>/base.json and support-tr.json.

Run inside the spike image from the spike directory. Stops at the first story with errors.
"""

import hashlib
import json
import sys
from pathlib import Path

from pipeline.annotation import build_layers, check_annotation
from pipeline.base_layer import build_base_layer, canonical_json
from pipeline.linguistics import Parser, analyze, load_parser
from pipeline.validators import check_story, errors

SPIKE_DIR = Path(__file__).parent
STORIES_DIR = SPIKE_DIR / "stories"
OUT_DIR = SPIKE_DIR / "out"


def content_hash(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()[:16]


def read_json(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def build_story(folder: Path, parse: Parser) -> tuple[dict, dict | None, list]:
    """Return base layer, support layer (None on errors) and every problem found."""
    levels = read_json(SPIKE_DIR / "levels.json")
    base = analyze(build_base_layer(read_json(folder / "story.json")), parse)
    rules = levels[base["level"]]
    annotation = read_json(folder / "annotation.json")
    problems = check_story(base, rules) + check_annotation(base, annotation, rules["question_count"])
    if errors(problems):
        return base, None, problems
    base, support = build_layers(base, annotation, lambda layer: content_hash(canonical_json(layer)))
    return base, support, problems


def main() -> None:
    parse = load_parser()
    for folder in sorted(p for p in STORIES_DIR.iterdir() if p.is_dir()):
        base, support, problems = build_story(folder, parse)
        words = sum(len(s["tokens"]) for s in base["sentences"])
        print(f"{folder.name}: {base['level']}, {len(base['sentences'])} sentences, {words} words")
        for problem in problems:
            print(f"  {problem.severity}: [{problem.code}] {problem.message}")
        if support is None:
            sys.exit(1)
        out = OUT_DIR / folder.name
        out.mkdir(parents=True, exist_ok=True)
        (out / "base.json").write_bytes(canonical_json(base))
        (out / "support-tr.json").write_bytes(canonical_json(support))


if __name__ == "__main__":
    main()
