import numpy as np
import pytest

from pipeline import speech
from pipeline.engine import SynthesisResult, Voice
from pipeline.timing_map import Mark
from record_words import WordRecorder, record_story

RATE = 24000
VOICE = Voice("en-us-1", "Heart", "en-US", "female", "af_heart", 0.8, True)


def sound(ms: int) -> np.ndarray:
    return (0.3 * np.sin(np.arange(RATE * ms // 1000) * 2 * np.pi * 220 / RATE)).astype(np.float32)


def quiet(ms: int) -> np.ndarray:
    return np.zeros(RATE * ms // 1000, dtype=np.float32)


class Engine:
    """Speaks a carrier, a pause and a tone; no pause before the word "stuck"."""

    def __init__(self):
        self.spoken = []

    def phonemes(self, text, voice):
        return "say."

    def synthesize_phonemes(self, phonemes, voice):
        self.spoken.append(phonemes)
        pause = 0 if "stuck" in phonemes else 200
        samples = np.concatenate([sound(300), quiet(pause), sound(400), quiet(200)])
        marks = [
            Mark("s", 0, 300), Mark(".", 300, 300 + pause), Mark(" ", 300 + pause, 300 + pause),
            Mark("b", 300 + pause, 700 + pause), Mark(".", 700 + pause, 900 + pause),
        ]
        return SynthesisResult(samples, RATE, marks)


def test_a_story_gets_one_clip_per_word(tmp_path):
    recorder = WordRecorder(Engine(), VOICE, "en", tmp_path / "cache")
    clips, audio, duration = record_story(recorder, ["bus", "man"], tmp_path, VOICE)
    assert len(clips) == 2 and clips[1][1] < duration
    assert (tmp_path / "words-en-us-1.m4a").read_bytes() == audio
    assert not (tmp_path / "words-en-us-1.wav").exists()


def test_a_word_is_synthesized_once_even_in_a_later_run(tmp_path):
    first, second = Engine(), Engine()
    spoken, rate = WordRecorder(first, VOICE, "en", tmp_path).record("bus")
    again, _ = WordRecorder(second, VOICE, "en", tmp_path).record("bus")
    assert rate == RATE
    assert first.spoken == ["say. bus."] and second.spoken == []
    np.testing.assert_array_equal(spoken, again)


def test_words_that_cannot_be_used_are_all_named(tmp_path):
    recorder = WordRecorder(Engine(), VOICE, "en", tmp_path)
    with pytest.raises(RuntimeError, match="stuck1.*stuck2"):
        record_story(recorder, ["bus", "stuck1", "stuck2"], tmp_path, VOICE)
    assert not (tmp_path / "words-en-us-1.m4a").exists()


def test_every_language_with_speech_rules_has_a_carrier_sentence():
    assert set(speech.WORD_CARRIER) == set(speech._TITLE_PERIOD)
