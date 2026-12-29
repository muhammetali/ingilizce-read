import numpy as np
import pytest
import soundfile as sf

from pipeline.encode import duration_ms, encode_aac, parse_loudness, second_pass_filter
from pipeline.sync_page import build_sync_page

LOG = """frame=1 size=N/A
[Parsed_loudnorm_0 @ 0x1]
{
    "input_i" : "-25.20",
    "input_tp" : "-5.90",
    "input_lra" : "3.10",
    "input_thresh" : "-35.40",
    "target_offset" : "0.10"
}
"""


def test_loudness_report_is_read_from_the_log():
    measured = parse_loudness(LOG)
    assert measured["input_i"] == "-25.20"
    text = second_pass_filter(measured)
    assert "measured_I=-25.20" in text
    assert "offset=0.10" in text
    assert text.endswith("linear=true")


def test_a_log_without_a_report_is_an_error():
    with pytest.raises(ValueError):
        parse_loudness("ffmpeg: nothing here")


def test_encoding_keeps_the_length_within_the_timing_tolerance(tmp_path):
    rate, seconds = 24000, 3.217
    wav, m4a = tmp_path / "tone.wav", tmp_path / "tone.m4a"
    sf.write(wav, 0.1 * np.sin(np.arange(int(rate * seconds)) * 2 * np.pi * 220 / rate), rate)
    encode_aac(wav, m4a)
    assert abs(duration_ms(m4a) - 3217) <= 50


def test_page_wraps_every_word_and_escapes_text():
    base = {
        "title": "A <Bus>",
        "paragraphs": [[0]],
        "sentences": [
            {
                "index": 0,
                "text": '"Run!" </script>',
                "tokens": [{"index": 0, "start": 1, "end": 4}],
            }
        ],
    }
    page = build_sync_page(base, [{"voice": "v", "label": "</script>", "audio": "a.m4a", "sentences": [], "guessed": [], "suspect": []}])
    assert '<span id="w0-0">Run</span>' in page
    assert "A &lt;Bus&gt;" in page
    assert page.count("</script>") == 1


def test_page_shows_translations_and_meanings_when_given():
    base = {"title": "T", "paragraphs": [[0]], "sentences": [
        {"index": 0, "text": "Run!", "tokens": [{"index": 0, "start": 0, "end": 3}]}]}
    support = {"sentences": [{"translation": "Koş!", "tokens": [{"gloss": "\"koş\""}]}]}
    page = build_sync_page(base, [], support)
    assert "<small>Koş!</small>" in page
    assert 'title="&quot;koş&quot;"' in page
