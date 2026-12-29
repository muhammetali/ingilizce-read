"""Record the single words of every built story: words-<voice>.m4a and words-<voice>.json.

Run build_content.py first. Run inside the spike image from the spike directory:

    python record_words.py [voice code ...]     no code means every voice
"""

import json
import sys
from pathlib import Path

import numpy as np
import soundfile as sf

from build_content import content_hash
from pipeline.assemble import to_ms
from pipeline.base_layer import SCHEMA_VERSION, canonical_json
from pipeline.checks import DURATION_TOLERANCE_MS
from pipeline.encode import OUTPUT_RATE, decode, encode_aac
from pipeline.engine import KokoroEngine, SynthesisResult, Voice
from pipeline.speech import WORD_CARRIER
from pipeline.timing_map import Mark
from pipeline.words import UncleanRecording, clip_problems, cut_word, join_clips, level, list_words

SPIKE_DIR = Path(__file__).parent
OUT_DIR = SPIKE_DIR / "out"
CACHE_DIR = OUT_DIR / "word-cache"


class WordRecorder:
    """Speaks words with one voice. What the engine returned is kept on disk.

    A word met in several stories is spoken once, and a run that was stopped, or a
    change in how words are cut, does not cost the slow synthesis again.
    """

    def __init__(self, engine: KokoroEngine, voice: Voice, language: str, cache: Path):
        self._engine = engine
        self._voice = voice
        self._carrier = engine.phonemes(WORD_CARRIER[language], voice)
        self._cache = cache
        cache.mkdir(parents=True, exist_ok=True)

    def record(self, phonemes: str) -> tuple[np.ndarray, int]:
        spoken = self._speak(f"{self._carrier} {phonemes}.")
        return level(cut_word(spoken.samples, spoken.marks, spoken.sample_rate)), spoken.sample_rate

    def _speak(self, phonemes: str) -> SynthesisResult:
        key = content_hash(repr((self._voice.provider_voice, self._voice.rate, phonemes)).encode())
        path = self._cache / f"{key}.npz"
        if path.is_file():
            with np.load(path) as kept:
                marks = [Mark(str(s), int(a), int(b)) for s, a, b in zip(kept["symbols"], kept["starts"], kept["ends"])]
                return SynthesisResult(kept["samples"], int(kept["sample_rate"]), marks)
        result = self._engine.synthesize_phonemes(phonemes, self._voice)
        partial = path.with_suffix(".part.npz")
        np.savez(
            partial, samples=result.samples, sample_rate=result.sample_rate,
            symbols=[m.symbol for m in result.marks], starts=[m.start_ms for m in result.marks],
            ends=[m.end_ms for m in result.marks],
        )
        partial.rename(path)
        return result


def record_story(recorder: WordRecorder, forms: list[str], out: Path, voice: Voice) -> tuple[list[list[int]], bytes, int]:
    words, refused = [], []
    for form in forms:
        try:
            samples, sample_rate = recorder.record(form)
            words.append(samples)
        except UncleanRecording as problem:
            refused.append(f"{form}: {problem}")
    if refused:
        raise RuntimeError(f"{out.name} {voice.code}: words that cannot be used: {refused}")
    samples, clips = join_clips(words, sample_rate)
    wav, m4a = out / f"words-{voice.code}.wav", out / f"words-{voice.code}.m4a"
    sf.write(wav, samples, sample_rate)
    encode_aac(wav, m4a)
    wav.unlink()

    heard = decode(m4a)
    problems = clip_problems(heard, OUTPUT_RATE, clips)
    if abs(to_ms(len(heard), OUTPUT_RATE) - to_ms(len(samples), sample_rate)) > DURATION_TOLERANCE_MS:
        problems.append("the encoded file has another length")
    if problems:
        raise RuntimeError(f"{m4a}: {problems}")
    return clips, m4a.read_bytes(), to_ms(len(heard), OUTPUT_RATE)


def main() -> None:
    voices = [Voice(**v) for v in json.loads((SPIKE_DIR / "voices.json").read_text(encoding="utf-8"))["voices"]]
    wanted = sys.argv[1:]
    engine = KokoroEngine(SPIKE_DIR / "models")
    for voice in (v for v in voices if not wanted or v.code in wanted):
        recorders: dict[str, WordRecorder] = {}
        for folder in sorted(p for p in OUT_DIR.iterdir() if (p / "base.json").is_file()):
            data = (folder / "base.json").read_bytes()
            base = json.loads(data)
            language = base["language"]
            recorder = recorders.setdefault(language, WordRecorder(engine, voice, language, CACHE_DIR))
            forms, sentences = list_words(base, lambda text: engine.phonemes(text, voice))
            clips, audio, duration_ms = record_story(recorder, forms, folder, voice)
            layer = {
                "schema": SCHEMA_VERSION,
                "story_id": base["story_id"],
                "voice": voice.code,
                "base_hash": content_hash(data),
                "audio_hash": content_hash(audio),
                "duration_ms": duration_ms,
                "clips": clips,
                "sentences": sentences,
            }
            (folder / f"words-{voice.code}.json").write_bytes(canonical_json(layer))
            print(f"{folder.name} {voice.code}: {len(forms)} words, {len(audio) // 1024} KB", flush=True)


if __name__ == "__main__":
    main()
