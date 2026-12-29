"""Checks on a finished story recording. They report problems; they do not repair them."""

import numpy as np

from pipeline.assemble import SILENCE_AMPLITUDE

DURATION_TOLERANCE_MS = 50
MIN_WPM, MAX_WPM = 90, 170


def timing_problems(base: dict, sentences: list[dict], expected_ms: int, audio_ms: int) -> list[str]:
    problems = []
    if [s["index"] for s in sentences] != [s["index"] for s in base["sentences"]]:
        problems.append("sentences are missing or out of order")
        return problems
    previous_end = 0
    for sentence, source in zip(sentences, base["sentences"]):
        if [t[0] for t in sentence["tokens"]] != [t["index"] for t in source["tokens"]]:
            problems.append(f"sentence {sentence['index']}: not every word has a time")
        for _, start, end in sentence["tokens"]:
            if start < previous_end or end < start:
                problems.append(f"sentence {sentence['index']}: times are not increasing")
                break
            previous_end = end
    if previous_end > audio_ms:
        problems.append("a word ends after the audio does")
    if abs(expected_ms - audio_ms) > DURATION_TOLERANCE_MS:
        problems.append(f"audio is {audio_ms} ms, expected {expected_ms} ms")
    words = sum(len(s["tokens"]) for s in sentences)
    wpm = words / audio_ms * 60_000
    if not MIN_WPM <= wpm <= MAX_WPM:
        problems.append(f"speaking pace is {wpm:.0f} words per minute")
    return problems


def silent_stretches(samples: np.ndarray, sample_rate: int, min_ms: int = 120) -> list[tuple[int, int]]:
    """Spans of at least `min_ms` in which the waveform stays quiet."""
    window = sample_rate // 100  # 10 ms
    count = len(samples) // window
    quiet = np.abs(samples[: count * window]).reshape(count, window).max(axis=1) <= SILENCE_AMPLITUDE
    stretches, start = [], None
    for position, is_quiet in enumerate([*quiet, False]):
        if is_quiet and start is None:
            start = position
        elif not is_quiet and start is not None:
            if (position - start) * 10 >= min_ms:
                stretches.append((start * 10, position * 10))
            start = None
    return stretches


def words_over_silence(sentences: list[dict], stretches: list[tuple[int, int]], limit_ms: int = 100):
    """Words whose highlight would sit on a pause. Independent evidence that a timing is wrong.

    A pause at the tail of a word is expected: the engine counts it into the last
    sound, and the highlight simply rests on the word that was just read.
    """
    found = []
    for sentence in sentences:
        for index, start, end in sentence["tokens"]:
            for quiet_from, quiet_to in stretches:
                overlap = min(end, quiet_to) - max(start, quiet_from)
                trailing = quiet_from - start >= limit_ms and quiet_to >= end
                if overlap > limit_ms and not trailing:
                    found.append((sentence["index"], index, overlap))
                    break
    return found
