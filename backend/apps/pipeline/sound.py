"""Sounds as bytes: 16-bit samples of one channel. Only this module starts ffmpeg."""

import io
import json
import math
import subprocess
import wave
from array import array
from pathlib import Path
from tempfile import TemporaryDirectory

from .errors import ProductionError

SAMPLE_BYTES = 2
LOUDEST = 32_767
SILENCE = 164
"""What nobody hears: about -46 dB."""
WINDOW_MS = 10
KEEP_HEAD_MS = 40
KEEP_TAIL_MS = 80
"""The silence that a trimmed sound has around it."""
STORY_LOUDNESS = -19.0
"""LUFS, for one channel."""
STORY_PEAK = -1.5
"""dBTP."""
WORD_LOUDNESS = 0.12
"""The mean level (RMS) of the sounding part of a word, of 1."""
WORD_PEAK = 0.89
OUTPUT_RATE = 44_100
BITRATE = "64k"
FFMPEG_SECONDS = 120
"""ffmpeg needs a few seconds for the sound of a story. One that takes this long hangs, and would keep the worker."""


class SoundError(ProductionError):
    """The sound cannot be read or written."""

    panel_text = "Ses dosyası işlenemedi."


def to_wav(samples: bytes, rate: int) -> bytes:
    buffer = io.BytesIO()
    with wave.open(buffer, "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(SAMPLE_BYTES)
        file.setframerate(rate)
        file.writeframes(samples)
    return buffer.getvalue()


def from_wav(data: bytes) -> tuple[bytes, int]:
    """The samples and their rate."""
    with wave.open(io.BytesIO(data), "rb") as file:
        if (file.getnchannels(), file.getsampwidth()) != (1, SAMPLE_BYTES):
            raise SoundError("The sound must have one channel of 16 bits.")
        return file.readframes(file.getnframes()), file.getframerate()


def silence(milliseconds: int, rate: int) -> bytes:
    return bytes(SAMPLE_BYTES * (milliseconds * rate // 1000))


def length_ms(samples: bytes, rate: int) -> int:
    return round(len(samples) * 1000 / SAMPLE_BYTES / rate)


def cut(samples: bytes, rate: int, start: int, end: int | None = None) -> bytes:
    """The part between two times in milliseconds."""
    return samples[len(silence(start, rate)) : None if end is None else len(silence(end, rate))]


def loud_windows(samples: bytes, rate: int) -> list[bool]:
    """For every WINDOW_MS whether anything is heard in it."""
    view, size = memoryview(samples).cast("h"), WINDOW_MS * rate // 1000
    parts = (view[start : start + size] for start in range(0, len(view), size))
    return [max(part) > SILENCE or min(part) < -SILENCE for part in parts]


def trim(samples: bytes, rate: int) -> tuple[bytes, int]:
    """The sound with exactly KEEP_HEAD_MS and KEEP_TAIL_MS around it, and by how much it now starts earlier."""
    loud = loud_windows(samples, rate)
    if not any(loud):
        raise SoundError("The sound is silent.")
    start = loud.index(True) * WINDOW_MS - KEEP_HEAD_MS
    end = (len(loud) - loud[::-1].index(True)) * WINDOW_MS + KEEP_TAIL_MS
    head = silence(max(-start, 0), rate)
    body = cut(samples, rate, max(start, 0), end)
    tail = silence(max(end - length_ms(samples, rate), 0), rate)
    return head + body + tail, start


def level(samples: bytes, rate: int) -> bytes:
    """A single word at the loudness that all words have, without distorting it."""
    view, size = memoryview(samples).cast("h"), WINDOW_MS * rate // 1000
    sounding = [
        value
        for number, is_loud in enumerate(loud_windows(samples, rate))
        if is_loud
        for value in view[number * size : (number + 1) * size]
    ]
    if not sounding:
        raise SoundError("The sound is silent.")
    mean = math.sqrt(sum(value * value for value in sounding) / len(sounding))
    gain = min(WORD_LOUDNESS * LOUDEST / mean, WORD_PEAK * LOUDEST / max(map(abs, sounding)))
    return array("h", (round(value * gain) for value in view)).tobytes()


def story_gain(samples: bytes, rate: int) -> float:
    """By how many decibels a whole story has to change to be as loud as all others.

    One value for all of it: changing sentence by sentence would make the loudness go up and down.
    """
    report = _ffmpeg(
        *("-nostats", "-f", "s16le", "-ar", str(rate), "-ac", "1", "-i", "pipe:0"),
        *("-af", "loudnorm=print_format=json", "-f", "null", "-"),
        data=samples,
        log_level="info",
    ).stderr.decode()
    measured = json.loads(report[report.rindex("{") : report.rindex("}") + 1])
    loudness, peak = float(measured["input_i"]), float(measured["input_tp"])
    if not math.isfinite(loudness):
        raise SoundError("The sound is too short or too quiet to measure.")
    return round(min(STORY_LOUDNESS - loudness, STORY_PEAK - peak), 2)


def to_m4a(samples: bytes, rate: int, gain: float = 0.0) -> bytes:
    """AAC in the form the app plays. The same samples always give the same bytes, and so the same file name."""
    with TemporaryDirectory() as folder:
        # A file, not a pipe: ffmpeg goes back to its beginning to write the index there.
        target = Path(folder) / "sound.m4a"
        _ffmpeg(
            *("-f", "s16le", "-ar", str(rate), "-ac", "1", "-i", "pipe:0"),
            *("-af", f"volume={gain}dB", "-ar", str(OUTPUT_RATE), "-c:a", "aac", "-b:a", BITRATE),
            *("-fflags", "+bitexact", "-flags:a", "+bitexact", "-movflags", "+faststart", str(target)),
            data=samples,
        )
        return target.read_bytes()


def from_m4a(data: bytes) -> bytes:
    """What a player hears, at OUTPUT_RATE."""
    with TemporaryDirectory() as folder:
        source = Path(folder) / "sound.m4a"
        source.write_bytes(data)
        return _ffmpeg("-i", str(source), "-f", "s16le", "-ac", "1", "-ar", str(OUTPUT_RATE), "pipe:1").stdout


def _ffmpeg(*arguments: str, data: bytes = b"", log_level: str = "error") -> subprocess.CompletedProcess[bytes]:
    command = ["ffmpeg", "-hide_banner", "-v", log_level, *arguments]
    try:
        result = subprocess.run(  # noqa: S603  (no user input)
            command, input=data, capture_output=True, check=False, timeout=FFMPEG_SECONDS
        )
    except subprocess.TimeoutExpired as error:
        raise SoundError(f"ffmpeg did not finish in {FFMPEG_SECONDS} s.") from error
    if result.returncode:
        raise SoundError(f"ffmpeg failed: {result.stderr.decode(errors='replace')[-600:]}")
    return result
