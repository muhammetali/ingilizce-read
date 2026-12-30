"""Kokoro, an open voice model that runs here. Its files are part of the image of the worker."""

from collections.abc import Sequence
from functools import cache
from pathlib import Path

import numpy as np
from django.conf import settings
from kokoro_onnx import Kokoro
from onnxruntime import InferenceSession, SessionOptions

from apps.audio.models import Voice
from apps.pipeline import sound
from apps.pipeline.language.rules import rules_of
from apps.pipeline.timing_map import Mark, Word, map_timings

from .base import ProviderError, ProviderMisconfigured, ProviderRejected, SynthesisResult

THREADS = 2
"""As many as the live server gives the worker processors. Left alone, the model starts one for each processor of the
machine, and they wait for each other: six times slower within that limit."""
MIN_PAUSE_MS = 60
MAX_LATE_MS = 200
"""The engine reports a sound a little later than it is heard; more than this is another sound."""


class WordNotClean(ProviderError):
    """A word cannot be separated from what was spoken before it."""

    panel_text = "Bir kelime temiz kaydedilemedi."
    try_again = False


class KokoroTts:
    def synthesize(self, text: str, words: Sequence[str], voice: Voice) -> SynthesisResult:
        samples, rate, marks = _speak(_phonemes(text, voice), voice)
        ours = [Word(self.pronunciation(word, voice), len(word)) for word in words]
        return SynthesisResult(sound.to_wav(samples, rate), map_timings(ours, marks, sound.length_ms(samples, rate)))

    def pronunciation(self, word: str, voice: Voice) -> str:
        return rules_of(voice.language.code).alone.get(word.lower()) or _phonemes(word, voice)

    def record_word(self, pronunciation: str, voice: Voice) -> bytes:
        """Spoken behind a throwaway sentence: some voices begin with a short sound that belongs to no word."""
        problems = []
        for carrier in rules_of(voice.language.code).carriers:
            samples, rate, marks = _speak(f"{_phonemes(carrier, voice)} {pronunciation}.", voice)
            try:
                return sound.to_wav(cut_word(samples, rate, marks), rate)
            except WordNotClean as error:
                problems.append(str(error))
        raise WordNotClean(f"{voice} {pronunciation}: {', '.join(problems)}")


def cut_word(samples: bytes, rate: int, marks: Sequence[Mark]) -> bytes:
    """What follows the first full stop, from the middle of the pause on."""
    stop = next(index for index, mark in enumerate(marks) if mark.symbol == ".")
    first = next(mark for mark in marks[stop + 1 :] if mark.symbol.isalpha())
    loud = sound.loud_windows(samples, rate)

    # The longest quiet stretch between the two words is the pause.
    pause_start = pause_end = run_start = marks[stop - 1].start_ms // sound.WINDOW_MS
    for window in range(run_start, min(len(loud), first.end_ms // sound.WINDOW_MS)):
        if loud[window]:
            run_start = window + 1
        elif window + 1 - run_start > pause_end - pause_start:
            pause_start, pause_end = run_start, window + 1
    if (pause_end - pause_start) * sound.WINDOW_MS < MIN_PAUSE_MS:
        raise WordNotClean("no pause before the word")
    if first.start_ms - pause_end * sound.WINDOW_MS > MAX_LATE_MS:
        raise WordNotClean("another sound before the word")
    return sound.cut(samples, rate, (pause_start + pause_end) // 2 * sound.WINDOW_MS)


def _phonemes(text: str, voice: Voice) -> str:
    return _engine().tokenizer.phonemize(text, voice.accent.lower())


def _speak(phonemes: str, voice: Voice) -> tuple[bytes, int, list[Mark]]:
    try:
        samples, rate, timings = _engine().create_timed(
            phonemes, voice.provider_voice, float(voice.rate), voice.accent.lower(), is_phonemes=True
        )
    except ValueError as error:  # an unknown voice, a speed out of range, nothing to speak
        raise ProviderRejected(str(error)) from error
    marks = [Mark(timing.phoneme, round(timing.start * 1000), round(timing.end * 1000)) for timing in timings]
    return (np.clip(samples, -1, 1) * 32767).astype("<i2").tobytes(), rate, marks


@cache
def _engine() -> Kokoro:
    if not settings.KOKORO_MODEL_DIR:
        raise ProviderMisconfigured("KOKORO_MODEL_DIR is empty; the image of the worker sets it.")
    folder = Path(settings.KOKORO_MODEL_DIR)
    try:
        options = SessionOptions()
        options.intra_op_num_threads = THREADS
        session = InferenceSession(str(folder / "model.onnx"), options, providers=["CPUExecutionProvider"])
        engine = Kokoro.from_session(session, str(folder / "voices.bin"))
    except Exception as error:  # the errors of onnxruntime have no class of their own in common
        raise ProviderMisconfigured(f"The voice model in {folder} cannot be loaded: {error}") from error
    if not engine.has_timings:
        raise ProviderMisconfigured("This export of the voice model does not say when it speaks which sound.")
    return engine
