import math
from array import array

import pytest

from apps.pipeline import sound


def hum(milliseconds, rate=24_000):
    count = milliseconds * rate // 1000
    return array("h", (round(8000 * math.sin(i / 10)) for i in range(count))).tobytes()


def test_wav_keeps_every_sample():
    samples = hum(120)
    assert sound.from_wav(sound.to_wav(samples, 24_000)) == (samples, 24_000)


def test_two_channels_are_refused():
    stereo = bytearray(sound.to_wav(hum(20), 24_000))
    stereo[22] = 2  # the number of channels
    stereo[32] = 4  # bytes per frame
    with pytest.raises(sound.SoundError):
        sound.from_wav(bytes(stereo))


def test_a_sound_that_takes_too_long_is_given_up(monkeypatch):
    # The program that encodes is another process; one that hangs would keep the worker for ever.
    monkeypatch.setattr(sound, "FFMPEG_SECONDS", 0.001, raising=False)
    with pytest.raises(sound.SoundError, match="did not finish"):
        sound.to_m4a(hum(1500), 24_000)


def test_silence_has_the_asked_length():
    assert sound.length_ms(sound.silence(300, 24_000), 24_000) == 300
    assert not any(sound.silence(300, 24_000))


def test_m4a_is_as_long_as_what_went_in_and_always_the_same():
    samples = hum(1500)
    encoded = sound.to_m4a(samples, 24_000)
    assert encoded[4:8] == b"ftyp"
    # The index comes before the sound, so that a player can start before it has everything.
    assert encoded.index(b"moov") < encoded.index(b"mdat")
    assert sound.length_ms(sound.from_m4a(encoded), sound.OUTPUT_RATE) == pytest.approx(1500, abs=50)
    assert sound.to_m4a(samples, 24_000) == encoded


def test_an_error_of_ffmpeg_is_reported():
    with pytest.raises(sound.SoundError, match="ffmpeg failed"):
        sound.from_m4a(b"no sound")


def around(before, milliseconds, after, rate=24_000):
    return sound.silence(before, rate) + hum(milliseconds, rate) + sound.silence(after, rate)


@pytest.mark.parametrize(("before", "after"), [(300, 500), (0, 0), (10, 300)])
def test_a_trimmed_sound_always_has_the_same_silence_around_it(before, after):
    samples, earlier = sound.trim(around(before, 200, after), 24_000)
    assert sound.length_ms(samples, 24_000) == sound.KEEP_HEAD_MS + 200 + sound.KEEP_TAIL_MS
    assert earlier == before - sound.KEEP_HEAD_MS
    loud = sound.loud_windows(samples, 24_000)
    assert loud.index(True) * sound.WINDOW_MS == sound.KEEP_HEAD_MS


def test_words_get_one_loudness_and_are_not_distorted():
    def loudness(samples):
        values = memoryview(samples).cast("h")
        return math.sqrt(sum(value * value for value in values) / len(values)) / sound.LOUDEST

    soft = array("h", (value // 20 for value in memoryview(hum(300)).cast("h"))).tobytes()
    for samples in (hum(300), soft):
        assert loudness(sound.level(samples, 24_000)) == pytest.approx(sound.WORD_LOUDNESS, rel=0.05)
    click = array("h", [200] * 3000 + [30_000] + [200] * 3000).tobytes()
    assert max(memoryview(sound.level(click, 24_000)).cast("h")) <= sound.WORD_PEAK * sound.LOUDEST + 1


def test_silence_has_no_loudness():
    quiet = sound.silence(500, 24_000)
    for change in (
        lambda: sound.trim(quiet, 24_000),
        lambda: sound.level(quiet, 24_000),
        lambda: sound.story_gain(quiet, 24_000),
    ):
        with pytest.raises(sound.SoundError):
            change()


def test_a_story_is_brought_to_its_loudness_without_passing_the_peak():
    samples = hum(3000)
    encoded = sound.to_m4a(samples, 24_000, sound.story_gain(samples, 24_000))
    assert sound.story_gain(sound.from_m4a(encoded), sound.OUTPUT_RATE) == pytest.approx(0, abs=0.3)
    # Soft almost everywhere, so its few loud places decide.
    view = array("h", memoryview(hum(6000)).cast("h"))
    for index in range(len(view)):
        if index % 48_000 > 2400:
            view[index] //= 60
        else:
            view[index] *= 3
    assert sound.story_gain(view.tobytes(), 24_000) < 1
