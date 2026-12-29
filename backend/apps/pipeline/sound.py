"""Sounds as bytes: 16-bit samples of one channel. Only this module starts ffmpeg."""

import io
import subprocess
import wave
from pathlib import Path
from tempfile import TemporaryDirectory

from .errors import ProductionError

SAMPLE_BYTES = 2
OUTPUT_RATE = 44_100
BITRATE = "64k"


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


def to_m4a(samples: bytes, rate: int) -> bytes:
    """AAC in the form the app plays. The same samples always give the same bytes, and so the same file name."""
    with TemporaryDirectory() as folder:
        # A file, not a pipe: ffmpeg goes back to its beginning to write the index there.
        target = Path(folder) / "sound.m4a"
        _ffmpeg(
            *("-f", "s16le", "-ar", str(rate), "-ac", "1", "-i", "pipe:0"),
            *("-ar", str(OUTPUT_RATE), "-c:a", "aac", "-b:a", BITRATE),
            *("-fflags", "+bitexact", "-flags:a", "+bitexact", "-movflags", "+faststart", str(target)),
            data=samples,
        )
        return target.read_bytes()


def from_m4a(data: bytes) -> bytes:
    """What a player hears, at OUTPUT_RATE."""
    with TemporaryDirectory() as folder:
        source = Path(folder) / "sound.m4a"
        source.write_bytes(data)
        return _ffmpeg("-i", str(source), "-f", "s16le", "-ac", "1", "-ar", str(OUTPUT_RATE), "pipe:1")


def _ffmpeg(*arguments: str, data: bytes = b"") -> bytes:
    command = ["ffmpeg", "-hide_banner", "-v", "error", *arguments]
    result = subprocess.run(command, input=data, capture_output=True, check=False)  # noqa: S603  (no user input)
    if result.returncode:
        raise SoundError(f"ffmpeg failed: {result.stderr.decode(errors='replace')[-600:]}")
    return result.stdout
