import numpy as np

from pipeline.assemble import (
    KEEP_HEAD_MS,
    KEEP_TAIL_MS,
    LEAD_IN_MS,
    PARAGRAPH_GAP_MS,
    SENTENCE_GAP_MS,
    TAIL_MS,
    Recording,
    join,
    to_ms,
    trim,
)
from pipeline.checks import silent_stretches, timing_problems, words_over_silence
from pipeline.timing_map import WordTime

RATE = 1000  # one sample per millisecond keeps the arithmetic readable


def tone(milliseconds):
    return np.full(milliseconds, 0.5, dtype=np.float32)


def quiet(milliseconds):
    return np.zeros(milliseconds, dtype=np.float32)


def recording(*words):
    samples = np.concatenate([quiet(300), tone(500), quiet(300)])
    return Recording(samples, [WordTime(i, start, end, False) for i, (start, end) in enumerate(words)])


def test_trim_keeps_a_margin_and_shifts_word_times():
    trimmed = trim(recording((300, 500), (500, 800)), RATE)
    assert len(trimmed.samples) == KEEP_HEAD_MS + 500 + KEEP_TAIL_MS
    assert [(w.start_ms, w.end_ms) for w in trimmed.words] == [(40, 240), (240, 540)]


def test_trim_leaves_a_silent_recording_alone():
    silent = Recording(quiet(200), [WordTime(0, 0, 200, True)])
    assert trim(silent, RATE) is silent


def test_join_adds_gaps_and_moves_word_times():
    part = Recording(tone(500), [WordTime(0, 0, 500, False)])
    audio, sentences = join([part, part, part], [[0, 1], [2]], RATE)

    second = LEAD_IN_MS + 500 + SENTENCE_GAP_MS
    third = second + 500 + PARAGRAPH_GAP_MS
    assert [s["start_ms"] for s in sentences] == [LEAD_IN_MS, second, third]
    assert to_ms(len(audio), RATE) == third + 500 + TAIL_MS
    assert audio[: LEAD_IN_MS].max() == 0
    assert audio[second] == np.float32(0.5)


def base_for(*word_counts):
    return {"sentences": [{"index": i, "tokens": [{"index": j} for j in range(n)]} for i, n in enumerate(word_counts)]}


def sentence(index, *spans):
    return {"index": index, "tokens": [[i, start, end] for i, (start, end) in enumerate(spans)]}


def test_good_timings_report_nothing():
    sentences = [sentence(0, (0, 400), (400, 800)), sentence(1, (1000, 1400))]
    assert timing_problems(base_for(2, 1), sentences, 1600, 1620) == []


def test_problems_are_reported():
    base = base_for(2, 1)
    overlapping = [sentence(0, (0, 500), (400, 800)), sentence(1, (1000, 1400))]
    assert "sentence 0: times are not increasing" in timing_problems(base, overlapping, 1600, 1600)

    incomplete = [sentence(0, (0, 400)), sentence(1, (1000, 1400))]
    assert "sentence 0: not every word has a time" in timing_problems(base, incomplete, 1600, 1600)

    good = [sentence(0, (0, 400), (400, 800)), sentence(1, (1000, 1400))]
    assert any("expected" in p for p in timing_problems(base, good, 1600, 1800))
    assert any("pace" in p for p in timing_problems(base, good, 20000, 20000))
    assert any("missing" in p for p in timing_problems(base, good[:1], 1600, 1600))


def test_a_word_highlighted_during_a_pause_is_found():
    samples = np.concatenate([tone(300), quiet(400), tone(300)])
    stretches = silent_stretches(samples, RATE)
    assert stretches == [(300, 700)]
    wrong = [sentence(0, (0, 300), (300, 800))]
    right = [sentence(0, (0, 300), (700, 1000))]
    assert words_over_silence(wrong, stretches) == [(0, 1, 400)]
    assert words_over_silence(right, stretches) == []


def test_a_pause_at_the_tail_of_a_word_is_not_a_problem():
    stretches = [(300, 700)]
    assert words_over_silence([sentence(0, (0, 500), (700, 1000))], stretches) == []
