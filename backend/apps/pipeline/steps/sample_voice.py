"""A voice introduces itself, for the person who chooses it in the panel."""

from django.core.files.base import ContentFile

from apps.audio.models import Voice
from apps.pipeline import sound
from apps.pipeline.language.rules import rules_of
from apps.pipeline.language.speech import speech_form
from apps.pipeline.language.tokenize import tokenize
from apps.pipeline.models import Job
from apps.pipeline.providers import tts_provider

from .base import Context, Step
from .speak import voice_hash


def _run(context: Context) -> None:
    voice = _voice(context.job)
    code = voice.language.code
    text = rules_of(code).voice_sample
    words = [speech_form(span.text, code) for span in tokenize(text, code)]
    samples, rate = sound.from_wav(tts_provider(voice).synthesize(speech_form(text, code), words, voice).wav)
    samples, _ = sound.trim(samples, rate)
    old = voice.sample.name
    encoded = sound.to_m4a(samples, rate, sound.story_gain(samples, rate))
    voice.sample.save(f"voices/{voice.code}.m4a", ContentFile(encoded), save=False)
    voice.save(update_fields=("sample", "updated_at"))
    if old:
        voice.sample.storage.delete(old)


def _voice(job: Job) -> Voice:
    return Voice.objects.select_related("language").get(pk=job.payload["voice"])


def _inputs(job: Job) -> object:
    voice = _voice(job)
    return voice_hash(voice, rules_of(voice.language.code).voice_sample)


STEP = Step("sample_voice", _run, _inputs)
