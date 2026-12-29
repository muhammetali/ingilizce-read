"""Join sentence recordings into one story recording and move the word times with them."""

from dataclasses import dataclass, replace

import numpy as np

from pipeline.timing_map import WordTime

KEEP_HEAD_MS = 40
KEEP_TAIL_MS = 80
SILENCE_AMPLITUDE = 0.005  # about -46 dBFS
LEAD_IN_MS = 200
SENTENCE_GAP_MS = 300
PARAGRAPH_GAP_MS = 600
TAIL_MS = 400


@dataclass(frozen=True)
class Recording:
    samples: np.ndarray
    words: list[WordTime]  # relative to the start of `samples`


def to_ms(sample_count: int, sample_rate: int) -> int:
    return round(sample_count * 1000 / sample_rate)


def to_samples(milliseconds: int, sample_rate: int) -> int:
    return milliseconds * sample_rate // 1000


def trim(recording: Recording, sample_rate: int) -> Recording:
    """Cut silence at both ends, keeping a short margin, and shift the word times."""
    loud = np.flatnonzero(np.abs(recording.samples) > SILENCE_AMPLITUDE)
    if loud.size == 0:
        return recording
    start = max(0, int(loud[0]) - to_samples(KEEP_HEAD_MS, sample_rate))
    end = min(len(recording.samples), int(loud[-1]) + 1 + to_samples(KEEP_TAIL_MS, sample_rate))
    cut = to_ms(start, sample_rate)
    duration = to_ms(end - start, sample_rate)

    def shift(value: int) -> int:
        return min(max(value - cut, 0), duration)

    words = [replace(word, start_ms=shift(word.start_ms), end_ms=shift(word.end_ms)) for word in recording.words]
    return Recording(recording.samples[start:end], words)


def join(
    recordings: list[Recording], paragraphs: list[list[int]], sample_rate: int
) -> tuple[np.ndarray, list[dict]]:
    """Return the story audio and, per sentence, its word times from the start of the story."""

    def silence(milliseconds: int) -> np.ndarray:
        return np.zeros(to_samples(milliseconds, sample_rate), dtype=np.float32)

    parts = [silence(LEAD_IN_MS)]
    length = len(parts[0])
    sentences = []
    for paragraph_number, paragraph in enumerate(paragraphs):
        for position, index in enumerate(paragraph):
            if position or paragraph_number:
                gap = silence(SENTENCE_GAP_MS if position else PARAGRAPH_GAP_MS)
                parts.append(gap)
                length += len(gap)
            recording = recordings[index]
            offset = to_ms(length, sample_rate)
            sentences.append(
                {
                    "index": index,
                    "start_ms": offset + recording.words[0].start_ms,
                    "end_ms": offset + recording.words[-1].end_ms,
                    "tokens": [[w.index, offset + w.start_ms, offset + w.end_ms] for w in recording.words],
                }
            )
            parts.append(recording.samples)
            length += len(recording.samples)
    parts.append(silence(TAIL_MS))
    return np.concatenate(parts).astype(np.float32), sentences
