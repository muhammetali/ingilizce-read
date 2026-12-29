import numpy as np
import pytest

from pipeline.timing_map import Mark
from pipeline.words import (
    CLIP_LEVEL, UncleanRecording, clip_problems, cut_word, join_clips, level, list_words,
)

RATE = 24000


def sound(ms: int, amplitude: float = 0.3) -> np.ndarray:
    return (amplitude * np.sin(np.arange(RATE * ms // 1000) * 2 * np.pi * 220 / RATE)).astype(np.float32)


def quiet(ms: int) -> np.ndarray:
    return np.zeros(RATE * ms // 1000, dtype=np.float32)


def token(start: int, end: int) -> dict:
    return {"start": start, "end": end}


BASE = {
    "language": "en",
    "sentences": [
        {"text": "The bus is a bus.", "tokens": [token(0, 3), token(4, 7), token(8, 10), token(11, 12), token(13, 16)]},
        {"text": "Get the bus.", "tokens": [token(0, 3), token(4, 7), token(8, 11)]},
    ],
}


def test_every_spoken_form_is_recorded_once():
    forms, sentences = list_words(BASE, lambda text: text.lower())
    assert forms == ["the", "bus", "is", "ɐ", "get"]
    assert sentences == [[0, 1, 2, 3, 1], [4, 0, 1]]


def test_the_article_is_not_read_as_a_letter():
    base = {"language": "en", "sentences": [{"text": "A bus.", "tokens": [token(0, 1), token(2, 5)]}]}
    forms, _ = list_words(base, lambda text: {"A": "ˈeɪ"}.get(text, text))
    assert forms == ["ɐ", "bus"]


def carrier(pause_ms: int, extra: np.ndarray | None = None):
    """A throwaway word, a pause and the wanted word, as the engine returns them."""
    extra = quiet(0) if extra is None else extra
    samples = np.concatenate([quiet(100), sound(300), quiet(pause_ms), extra, sound(500), quiet(200)])
    word_at = 400 + pause_ms + len(extra) * 1000 // RATE
    marks = [
        Mark("j", 100, 200), Mark("s", 200, 400), Mark(".", 400, 400 + pause_ms), Mark(" ", 400 + pause_ms, word_at),
        Mark("b", word_at, word_at + 200), Mark("s", word_at + 200, word_at + 500), Mark(".", word_at + 500, word_at + 700),
    ]
    return samples, marks


def test_only_the_wanted_word_is_kept():
    word = cut_word(*carrier(200), RATE)
    assert len(word) * 1000 // RATE == pytest.approx(40 + 500 + 80, abs=12)
    assert np.abs(word[: RATE * 30 // 1000]).max() < 0.005


def test_a_word_that_runs_into_the_one_before_it_is_refused():
    with pytest.raises(UncleanRecording):
        cut_word(*carrier(20), RATE)


def test_a_sound_that_is_not_part_of_the_word_is_refused():
    # Some voices start with a short "uh" that no phoneme accounts for.
    with pytest.raises(UncleanRecording):
        cut_word(*carrier(200, extra=sound(250)), RATE)


def test_all_words_are_equally_loud():
    def loudness(samples):
        return np.sqrt((samples[np.abs(samples) > 0.005] ** 2).mean())

    soft, loud = level(sound(400, 0.05)), level(sound(400, 0.6))
    assert loudness(soft) == pytest.approx(CLIP_LEVEL, rel=0.05)
    assert loudness(loud) == pytest.approx(CLIP_LEVEL, rel=0.05)


def test_clips_start_and_end_in_silence_and_never_touch():
    words = [np.concatenate([quiet(40), sound(ms), quiet(80)]) for ms in (300, 500, 400)]
    samples, clips = join_clips(words, RATE)
    assert len(clips) == 3
    assert clip_problems(samples, RATE, clips) == []
    for (_, end), (start, _) in zip(clips, clips[1:]):
        assert start - end >= 200


def test_a_clip_that_cuts_into_sound_is_reported():
    samples = np.concatenate([quiet(200), sound(300), quiet(200)])
    assert clip_problems(samples, RATE, [[100, 600]]) == []
    assert "clip 0 starts in sound" in clip_problems(samples, RATE, [[250, 600]])
    assert "clip 0 ends in sound" in clip_problems(samples, RATE, [[100, 400]])
    assert "clip 0 is silent" in clip_problems(samples, RATE, [[0, 150]])
