"""Story audio to AAC with one loudness adjustment over the whole story (ffmpeg)."""

import json
import subprocess
from pathlib import Path

import numpy as np

TARGET_LUFS = -19.0
TARGET_PEAK_DBTP = -1.5
TARGET_RANGE_LU = 11.0
OUTPUT_RATE = 44100
BITRATE = "64k"

_TARGET = f"loudnorm=I={TARGET_LUFS}:TP={TARGET_PEAK_DBTP}:LRA={TARGET_RANGE_LU}"


def parse_loudness(ffmpeg_log: str) -> dict:
    """The measurement pass prints its JSON report as the last {...} block of the log."""
    start, end = ffmpeg_log.rfind("{"), ffmpeg_log.rfind("}")
    if start < 0 or end < start:
        raise ValueError("no loudness report in the ffmpeg log")
    return json.loads(ffmpeg_log[start : end + 1])


def second_pass_filter(measured: dict) -> str:
    return (
        f"{_TARGET}:measured_I={measured['input_i']}:measured_TP={measured['input_tp']}"
        f":measured_LRA={measured['input_lra']}:measured_thresh={measured['input_thresh']}"
        f":offset={measured['target_offset']}:linear=true"
    )


def encode_aac(wav: Path, m4a: Path) -> None:
    measure = _ffmpeg("-i", str(wav), "-af", f"{_TARGET}:print_format=json", "-f", "null", "-")
    _ffmpeg(
        "-y", "-i", str(wav), "-af", second_pass_filter(parse_loudness(measure)),
        "-ar", str(OUTPUT_RATE), "-ac", "1", "-c:a", "aac", "-b:a", BITRATE,
        "-movflags", "+faststart", str(m4a),
    )


def decode(path: Path) -> np.ndarray:
    """The audio as a player hears it, at OUTPUT_RATE, between -1 and 1."""
    result = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", str(path), "-f", "s16le", "-ac", "1", "-ar", str(OUTPUT_RATE), "-"],
        check=True, capture_output=True,
    )
    return np.frombuffer(result.stdout, np.int16).astype(np.float32) / 32768


def duration_ms(path: Path) -> int:
    """Length of the decoded audio. The duration stored in the file is coarsely rounded."""
    return round(len(decode(path)) / OUTPUT_RATE * 1000)


def _ffmpeg(*arguments: str) -> str:
    result = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", *arguments], capture_output=True, text=True)
    if result.returncode != 0:
        raise RuntimeError(f"ffmpeg failed: {result.stderr[-600:]}")
    return result.stderr
