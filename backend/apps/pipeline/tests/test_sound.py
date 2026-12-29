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
