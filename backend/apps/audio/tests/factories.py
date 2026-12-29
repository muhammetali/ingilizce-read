from itertools import count

from apps.audio.models import SentenceAudio, Voice
from apps.content.models import Sentence
from apps.curriculum.tests.factories import make_language

_next = count(1).__next__


def make_voice(**values) -> Voice:
    number = _next()
    defaults = {
        "code": f"x-voice-{number}",
        "display_name": f"Voice {number}",
        "accent": "x-ACCENT",
        "gender": Voice.Gender.FEMALE,
        "provider": Voice.Provider.FAKE,
        "provider_voice": "fake",
    }
    if "language" not in values:
        defaults["language"] = make_language()
    return Voice.objects.create(**{**defaults, **values})


def make_sentence_audio(sentence: Sentence, voice: Voice) -> SentenceAudio:
    return SentenceAudio.objects.create(
        sentence=sentence,
        voice=voice,
        input_hash="0" * 64,
        file="sentences/fake.wav",
        duration_ms=1000,
        timings=[[token.index, token.index * 100, token.index * 100 + 100] for token in sentence.tokens.all()],
        timing_source=SentenceAudio.TimingSource.ENGINE,
    )
