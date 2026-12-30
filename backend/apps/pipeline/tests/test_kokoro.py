"""The real voice model, in the image of the worker."""

import math
from array import array

import pytest

from apps.audio.tests.factories import make_voice
from apps.curriculum.tests.factories import make_language
from apps.pipeline import sound
from apps.pipeline.language.rules import rules_of
from apps.pipeline.language.speech import respell
from apps.pipeline.providers import tts_provider
from apps.pipeline.providers.base import ProviderMisconfigured, ProviderRejected
from apps.pipeline.timing_map import Mark

pytestmark = [pytest.mark.worker, pytest.mark.django_db]
RATE = 24_000


@pytest.fixture
def voice():
    return make_voice(
        language=make_language(code="en"), provider="kokoro", provider_voice="af_heart", accent="en-US", rate=0.8
    )


def test_a_sentence_is_spoken_with_a_time_for_every_word(voice):
    result = tts_provider(voice).synthesize("A red bus stops.", ["A", "red", "bus", "stops"], voice)
    samples, rate = sound.from_wav(result.wav)
    assert 1000 < sound.length_ms(samples, rate) < 4000
    assert len(result.times) == 4
    assert not any(time.is_guessed or time.is_different for time in result.times)
    loud = sound.loud_windows(samples, rate)
    for time in result.times:
        assert time.end_ms - time.start_ms >= 40
        assert any(loud[time.start_ms // sound.WINDOW_MS : time.end_ms // sound.WINDOW_MS])


def test_a_word_alone_has_silence_on_both_sides(voice):
    tts = tts_provider(voice)
    samples, rate = sound.from_wav(tts.record_word(tts.pronunciation("ticket", voice), voice))
    loud = sound.loud_windows(samples, rate)
    assert 200 < sound.length_ms(samples, rate) < 1500
    assert not any(loud[:2])
    assert not loud[-1]
    assert any(loud)


def test_a_word_is_recorded_although_the_voice_makes_no_pause_after_the_first_carrier():
    """Found with a real story: this voice runs "This is the word. Seat." together."""
    voice = make_voice(
        language=make_language(code="en"), provider="kokoro", provider_voice="am_michael", accent="en-US", rate=0.85
    )
    tts = tts_provider(voice)
    samples, rate = sound.from_wav(tts.record_word(tts.pronunciation("seat", voice), voice))
    loud = sound.loud_windows(samples, rate)
    assert not any(loud[:2])
    assert 200 < sound.length_ms(samples, rate) < 1500


def test_an_article_alone_is_not_the_name_of_a_letter(voice):
    assert tts_provider(voice).pronunciation("A", voice) == "ɐ"


SOUNDS = [
    ("read", "VBD", "", "ɹˈɛd"),
    ("close", "VB", "", "klˈoʊz"),
    ("use", "VB", "", "jˈuːz"),
    ("uses", "VBZ", "", "jˈuːzᵻz"),
    ("used", "VBD", "to", "jˈuːst"),
    ("live", "VB", "", "lˈɪv"),
    ("lives", "VBZ", "", "lˈɪvz"),
    ("excuse", "VB", "", "ɛkskjˈuːz"),
    ("tear", "VB", "", "tˈɛɹ"),
    ("tears", "VBZ", "", "tˈɛɹz"),
    ("wind", "VB", "", "wˈaɪnd"),
]


@pytest.mark.parametrize(("word", "tag", "following", "expected"), SOUNDS)
def test_a_respelled_word_has_its_other_sound(voice, word, tag, following, expected):
    [spoken_as, *_] = respell([word, following], [tag, ""], "en")
    tts = tts_provider(voice)
    assert tts.pronunciation(spoken_as, voice) == expected
    assert tts.pronunciation(word, voice) != expected


def test_every_respelling_is_listened_to():
    assert {(rule.word, rule.before) for rule in rules_of("en").respellings} == {(s[0], s[2]) for s in SOUNDS}


@pytest.mark.parametrize("change", [{"provider_voice": "nobody"}, {"rate": 9}])
def test_a_voice_that_the_model_does_not_have_is_refused(voice, change):
    for name, value in change.items():
        setattr(voice, name, value)
    with pytest.raises(ProviderRejected):
        tts_provider(voice).synthesize("Yes.", ["Yes"], voice)


def test_a_missing_or_broken_model_is_reported(voice, settings, tmp_path):
    from apps.pipeline.providers import kokoro

    for folder, prepare in (("", None), (tmp_path, None), (tmp_path, lambda name: (tmp_path / name).write_bytes(b"x"))):
        for name in ("model.onnx", "voices.bin") if prepare else ():
            prepare(name)
        settings.KOKORO_MODEL_DIR = str(folder)
        kokoro._engine.cache_clear()
        with pytest.raises(ProviderMisconfigured):
            tts_provider(voice).pronunciation("bus", voice)
    kokoro._engine.cache_clear()


def test_the_model_does_not_start_more_threads_than_the_server_lets_it_use():
    from apps.pipeline.providers import kokoro

    assert kokoro._engine().sess.get_session_options().intra_op_num_threads == kokoro.THREADS


# Cutting a word off, with made-up sounds


def hum(ms):
    return array(
        "h", (round(9000 * math.sin(i * 2 * math.pi * 220 / RATE)) for i in range(RATE * ms // 1000))
    ).tobytes()


def spoken(pause_ms, extra=b""):
    """A throwaway word, a pause and the wanted word, as the engine returns them."""
    quiet = [sound.silence(ms, RATE) for ms in (100, pause_ms, 200)]
    samples = quiet[0] + hum(300) + quiet[1] + extra + hum(500) + quiet[2]
    at = 400 + pause_ms + sound.length_ms(extra, RATE)
    marks = [
        *(Mark("j", 100, 200), Mark("s", 200, 400), Mark(".", 400, 400 + pause_ms), Mark(" ", 400 + pause_ms, at)),
        *(Mark("b", at, at + 200), Mark("s", at + 200, at + 500), Mark(".", at + 500, at + 700)),
    ]
    return samples, RATE, marks


def test_only_the_wanted_word_is_kept():
    from apps.pipeline.providers.kokoro import cut_word

    samples, _ = sound.trim(cut_word(*spoken(200)), RATE)
    expected = sound.KEEP_HEAD_MS + 500 + sound.KEEP_TAIL_MS
    assert sound.length_ms(samples, RATE) == pytest.approx(expected, abs=2 * sound.WINDOW_MS)


@pytest.mark.parametrize(
    ("pause", "extra", "message"), [(20, 0, "no pause"), (200, 250, "another sound")], ids=["joined", "extra sound"]
)
def test_a_word_that_cannot_be_separated_is_refused(pause, extra, message):
    from apps.pipeline.providers.kokoro import WordNotClean, cut_word

    with pytest.raises(WordNotClean, match=message):
        cut_word(*spoken(pause, hum(extra)))


@pytest.fixture
def carriers_tried(voice, monkeypatch):
    """An engine that makes a pause only after the carriers whose numbers are given."""
    from apps.pipeline.providers import kokoro

    carriers, tried = rules_of("en").carriers, []

    def pausing_after(*numbers):
        def speak(phonemes, _voice):
            number = next(n for n, carrier in enumerate(carriers) if phonemes.startswith(carrier))
            tried.append(number)
            return spoken(200 if number in numbers else 20)

        monkeypatch.setattr(kokoro, "_phonemes", lambda text, _voice: text)
        monkeypatch.setattr(kokoro, "_speak", speak)
        return tried

    return pausing_after


def test_the_next_carrier_is_spoken_only_if_the_word_is_not_clean(voice, carriers_tried):
    tried = carriers_tried(0, 1)
    tts_provider(voice).record_word("bus", voice)
    assert tried == [0]


def test_a_word_that_is_clean_after_no_carrier_is_refused_with_its_name(voice, carriers_tried):
    from apps.pipeline.providers.kokoro import WordNotClean

    tried = carriers_tried()
    with pytest.raises(WordNotClean, match="bus: no pause"):
        tts_provider(voice).record_word("bus", voice)
    assert tried == list(range(len(rules_of("en").carriers)))
    assert len(tried) > 1
