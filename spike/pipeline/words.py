"""Record every word of a story on its own, for the speaker button of the word bubble.

A word cannot be cut out of the narration: in connected speech most words run into
each other without any silence between them. So each word is spoken alone, behind a
throwaway sentence and a pause, because some voices start an utterance with a short
extra sound. All words of a story share one audio file, with silence around each.
"""

from collections.abc import Callable

import numpy as np

from pipeline.assemble import KEEP_HEAD_MS, KEEP_TAIL_MS, SILENCE_AMPLITUDE, to_ms, to_samples
from pipeline.speech import speech_text, word_phonemes
from pipeline.timing_map import Mark

MIN_PAUSE_MS = 60
# The engine reports a sound a little later than it is heard; more than this is another sound.
MAX_EARLY_MS = 200
CLIP_LEVEL = 0.12  # loudness (RMS) of the sounding part of every word
MAX_PEAK = 0.89
GAP_MS = 400
CLIP_MARGIN_MS = 80  # silence kept inside a clip, on both sides
_WINDOW_MS = 10
_EDGE_MS = 20


class UncleanRecording(Exception):
    """The word cannot be separated from what was spoken before it."""


def list_words(base: dict, phonemes: Callable[[str], str]) -> tuple[list[str], list[list[int]]]:
    """The distinct pronunciations of a story and, per sentence, which one each word uses."""
    language = base["language"]
    forms: dict[str, int] = {}
    sentences = []
    for sentence in base["sentences"]:
        shown = (sentence["text"][token["start"] : token["end"]] for token in sentence["tokens"])
        spoken = (word_phonemes(speech_text(text, language), language, phonemes) for text in shown)
        sentences.append([forms.setdefault(form, len(forms)) for form in spoken])
    return list(forms), sentences


def cut_word(samples: np.ndarray, marks: list[Mark], sample_rate: int) -> np.ndarray:
    """Keep the word after the first full stop, with a short silence on both sides."""
    stop = next(index for index, mark in enumerate(marks) if mark.symbol == ".")
    first = next(mark for mark in marks[stop + 1 :] if mark.symbol.isalpha())
    loud = _loud_windows(samples, sample_rate)

    # The longest quiet stretch between the two words is the pause.
    pause_start = pause_end = run_start = marks[stop - 1].start_ms // _WINDOW_MS
    for window in range(run_start, min(len(loud), first.end_ms // _WINDOW_MS)):
        if loud[window]:
            run_start = window + 1
        elif window + 1 - run_start > pause_end - pause_start:
            pause_start, pause_end = run_start, window + 1
    if (pause_end - pause_start) * _WINDOW_MS < MIN_PAUSE_MS:
        raise UncleanRecording("no pause before the word")
    if first.start_ms - pause_end * _WINDOW_MS > MAX_EARLY_MS:
        raise UncleanRecording("another sound before the word")

    last = int(np.flatnonzero(loud)[-1]) + 1
    start = to_samples(pause_end * _WINDOW_MS - KEEP_HEAD_MS, sample_rate)
    end = to_samples(last * _WINDOW_MS + KEEP_TAIL_MS, sample_rate)
    return samples[start:end]


def level(samples: np.ndarray) -> np.ndarray:
    """Bring a word to the common loudness, without clipping it."""
    sounding = samples[np.abs(samples) > SILENCE_AMPLITUDE]
    if sounding.size == 0:
        raise UncleanRecording("the recording is silent")
    gain = min(CLIP_LEVEL / np.sqrt((sounding**2).mean()), MAX_PEAK / np.abs(samples).max())
    return (samples * gain).astype(np.float32)


def join_clips(words: list[np.ndarray], sample_rate: int) -> tuple[np.ndarray, list[list[int]]]:
    """One recording with all words, and where each of them starts and ends (ms)."""
    gap = np.zeros(to_samples(GAP_MS, sample_rate), dtype=np.float32)
    parts, clips, length = [gap], [], len(gap)
    for word in words:
        start = to_ms(length, sample_rate) - CLIP_MARGIN_MS
        length += len(word)
        clips.append([start, to_ms(length, sample_rate) + CLIP_MARGIN_MS])
        parts += [word, gap]
        length += len(gap)
    return np.concatenate(parts), clips


def clip_problems(samples: np.ndarray, sample_rate: int, clips: list[list[int]]) -> list[str]:
    """Checks on the finished file. A clip must hold sound, and begin and end in silence."""
    problems = []
    edge = to_samples(_EDGE_MS, sample_rate)
    for index, (start, end) in enumerate(clips):
        clip = np.abs(samples[to_samples(start, sample_rate) : to_samples(end, sample_rate)])
        if clip.size == 0 or clip.max() <= SILENCE_AMPLITUDE:
            problems.append(f"clip {index} is silent")
            continue
        if clip[:edge].max() > SILENCE_AMPLITUDE:
            problems.append(f"clip {index} starts in sound")
        if clip[-edge:].max() > SILENCE_AMPLITUDE:
            problems.append(f"clip {index} ends in sound")
    return problems


def _loud_windows(samples: np.ndarray, sample_rate: int) -> np.ndarray:
    size = to_samples(_WINDOW_MS, sample_rate)
    count = len(samples) // size
    return np.abs(samples[: count * size]).reshape(count, size).max(axis=1) > SILENCE_AMPLITUDE
