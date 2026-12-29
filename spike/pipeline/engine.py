"""Kokoro behind a small interface: text in, audio and phoneme timings out."""

from dataclasses import dataclass
from pathlib import Path

import numpy as np

from pipeline.timing_map import Mark


@dataclass(frozen=True)
class Voice:
    code: str
    name: str
    accent: str
    gender: str
    provider_voice: str
    rate: float
    is_default: bool


@dataclass(frozen=True)
class SynthesisResult:
    samples: np.ndarray
    sample_rate: int
    marks: list[Mark]


class KokoroEngine:
    def __init__(self, model_dir: Path):
        from kokoro_onnx import Kokoro  # imported here so other modules do not need the engine

        self._kokoro = Kokoro(str(model_dir / "kokoro-v1.0.onnx"), str(model_dir / "voices-v1.0.bin"))
        if not self._kokoro.has_timings:
            raise RuntimeError("the model reports no phoneme durations")

    def phonemes(self, text: str, voice: Voice) -> str:
        return self._kokoro.tokenizer.phonemize(text, voice.accent.lower())

    def synthesize(self, text: str, voice: Voice) -> SynthesisResult:
        return self._create(text, voice, is_phonemes=False)

    def synthesize_phonemes(self, phonemes: str, voice: Voice) -> SynthesisResult:
        return self._create(phonemes, voice, is_phonemes=True)

    def _create(self, text: str, voice: Voice, *, is_phonemes: bool) -> SynthesisResult:
        samples, sample_rate, timings = self._kokoro.create_timed(
            text, voice=voice.provider_voice, speed=voice.rate, lang=voice.accent.lower(), is_phonemes=is_phonemes
        )
        marks = [Mark(t.phoneme, round(t.start * 1000), round(t.end * 1000)) for t in timings]
        return SynthesisResult(samples, sample_rate, marks)
