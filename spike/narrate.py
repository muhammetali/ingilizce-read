"""Narrate every built story with every voice: audio, word timings and a test page.

Run build_content.py first. Run inside the spike image from the spike directory.
"""

import json
import sys
from pathlib import Path

import soundfile as sf

from pipeline.assemble import Recording, join, to_ms, trim
from build_content import content_hash
from pipeline.base_layer import SCHEMA_VERSION, canonical_json
from pipeline.checks import silent_stretches, timing_problems, words_over_silence
from pipeline.encode import duration_ms, encode_aac
from pipeline.engine import KokoroEngine, Voice
from pipeline.speech import speech_text
from pipeline.sync_page import build_sync_page
from pipeline.timing_map import Word, map_timings, needs_review

SPIKE_DIR = Path(__file__).parent
OUT_DIR = SPIKE_DIR / "out"
GENDER_LABELS = {"female": "Kadın", "male": "Erkek"}


def record_sentence(engine: KokoroEngine, voice: Voice, sentence: dict, language: str):
    result = engine.synthesize(speech_text(sentence["text"], language), voice)
    words = []
    for token in sentence["tokens"]:
        shown = sentence["text"][token["start"] : token["end"]]
        words.append(Word(engine.phonemes(speech_text(shown, language), voice), len(shown)))
    times = map_timings(words, result.marks, to_ms(len(result.samples), result.sample_rate))
    return trim(Recording(result.samples, times), result.sample_rate), result.sample_rate, needs_review(times)


def narrate(engine: KokoroEngine, voice: Voice, base: dict, base_hash: str, out: Path) -> dict:
    recordings, review = [], []
    for sentence in base["sentences"]:
        recording, sample_rate, doubtful = record_sentence(engine, voice, sentence, base["language"])
        recordings.append(recording)
        if doubtful:
            review.append(sentence["index"])
    audio, sentences = join(recordings, base["paragraphs"], sample_rate)

    wav = out / f"audio-{voice.code}.wav"
    m4a = out / f"audio-{voice.code}.m4a"
    sf.write(wav, audio, sample_rate)
    encode_aac(wav, m4a)
    wav.unlink()

    audio_ms = duration_ms(m4a)
    timings = {
        "schema": SCHEMA_VERSION,
        "story_id": base["story_id"],
        "voice": voice.code,
        "base_hash": base_hash,
        "audio_hash": content_hash(m4a.read_bytes()),
        "duration_ms": audio_ms,
        "sentences": sentences,
    }
    (out / f"timings-{voice.code}.json").write_bytes(canonical_json(timings))

    guessed = [[s, w.index] for s, r in enumerate(recordings) for w in r.words if w.interpolated]
    suspect = [[s, w] for s, w, _ in words_over_silence(sentences, silent_stretches(audio, sample_rate))]
    words = sum(len(s["tokens"]) for s in sentences)
    print(f"{voice.code} {voice.provider_voice}: {audio_ms / 1000:.1f} s, {words / audio_ms * 60_000:.0f} wpm, "
          f"{m4a.stat().st_size // 1024} KB")
    print(f"  guessed words: {len(guessed)}  sentences to review: {review}  words over silence: {len(suspect)}")
    for problem in timing_problems(base, sentences, to_ms(len(audio), sample_rate), audio_ms):
        print(f"  PROBLEM: {problem}")
    for label, pairs in (("guessed", guessed), ("over silence", suspect)):
        for s, w in pairs:
            token = base["sentences"][s]["tokens"][w]
            print(f"    {label}: sentence {s} '{base['sentences'][s]['text'][token['start']:token['end']]}'")
    return {
        "voice": voice.code,
        "label": f"{GENDER_LABELS[voice.gender]} ({voice.name})",
        "audio": m4a.name,
        "sentences": sentences,
        "guessed": guessed,
        "suspect": suspect,
    }


def main() -> None:
    voices = [Voice(**v) for v in json.loads((SPIKE_DIR / "voices.json").read_text(encoding="utf-8"))["voices"]]
    engine = KokoroEngine(SPIKE_DIR / "models")
    wanted = sys.argv[1:]  # story folder names; none means all
    for folder in sorted(p for p in OUT_DIR.iterdir() if (p / "base.json").is_file()):
        if wanted and folder.name not in wanted:
            continue
        data = (folder / "base.json").read_bytes()
        base = json.loads(data)
        print(f"== {folder.name}")
        narrations = [narrate(engine, voice, base, content_hash(data), folder) for voice in voices]
        support = json.loads((folder / "support-tr.json").read_text(encoding="utf-8"))
        (folder / "sync.html").write_text(build_sync_page(base, narrations, support), encoding="utf-8")
        print("page:", folder / "sync.html")


if __name__ == "__main__":
    main()
