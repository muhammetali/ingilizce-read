"""Write out/base.json from story.json. Run from the spike directory."""

import json
from pathlib import Path

from pipeline.base_layer import build_base_layer, canonical_json
from pipeline.linguistics import analyze, load_parser

SPIKE_DIR = Path(__file__).parent


def main() -> None:
    story = json.loads((SPIKE_DIR / "story.json").read_text(encoding="utf-8"))
    base = analyze(build_base_layer(story), load_parser())
    out = SPIKE_DIR / "out" / "base.json"
    out.parent.mkdir(exist_ok=True)
    out.write_bytes(canonical_json(base))
    words = sum(len(sentence["tokens"]) for sentence in base["sentences"])
    print(f"{out.name}: {len(base['sentences'])} sentences, {words} words")
    for sentence in base["sentences"]:
        print(f"  {sentence['index']:2d} ({len(sentence['tokens'])}) {sentence['text']}")


if __name__ == "__main__":
    main()
