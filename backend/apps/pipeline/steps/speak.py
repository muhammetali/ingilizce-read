"""The sounds of a story in one voice: every sentence, the whole story, and every word alone."""

import hashlib
from itertools import pairwise
from typing import NamedTuple

from django.core.files.base import ContentFile
from django.db import transaction

from apps.audio.models import Narration, SentenceAudio, Voice, WordRecording
from apps.content.models import Sentence, Story
from apps.pipeline import sound
from apps.pipeline.providers.base import SynthesisResult, TtsProvider

LEAD_IN_MS = 200
SENTENCE_GAP_MS = 300
PARAGRAPH_GAP_MS = 600
TAIL_MS = 400
WORD_GAP_MS = 400
CLIP_MARGIN_MS = 80
"""Silence that belongs to the recording of a word, on both sides."""


class SpeechError(Exception):
    """The voice did not speak the text that it was given."""


class Spoken(NamedTuple):
    samples: bytes
    rate: int
    times: list[list[int]]
    """[word, start, end] in milliseconds."""


class Joined(NamedTuple):
    samples: bytes
    rate: int
    places: list[int]
    """Where every part starts, in milliseconds."""


@transaction.atomic
def speak_story(story: Story, voice: Voice, tts: TtsProvider) -> Narration:
    sentences = list(story.sentences.prefetch_related("tokens"))
    spoken = [_speak_sentence(sentence, voice, tts) for sentence in sentences]
    paragraphs = [sentence.paragraph_index for sentence in sentences]
    gaps = [SENTENCE_GAP_MS if before == after else PARAGRAPH_GAP_MS for before, after in pairwise(paragraphs)]
    whole = join(spoken, gaps, LEAD_IN_MS, TAIL_MS)
    timings = [
        _moved(sentence.index, part.times, place)
        for sentence, part, place in zip(sentences, spoken, whole.places, strict=True)
    ]

    forms: dict[str, int] = {}
    uses = [[forms.setdefault(_pronunciation(token.text), len(forms)) for token in s.tokens.all()] for s in sentences]
    recordings = [_record_word(form, voice, tts) for form in forms]
    words = join(recordings, [WORD_GAP_MS] * (len(recordings) - 1), WORD_GAP_MS, WORD_GAP_MS)
    clips = [
        [place + part.times[0][1] - CLIP_MARGIN_MS, place + part.times[-1][2] + CLIP_MARGIN_MS]
        for part, place in zip(recordings, words.places, strict=True)
    ]

    narration = Narration(
        story=story,
        voice=voice,
        duration_ms=sound.length_ms(whole.samples, whole.rate),
        timings=timings,
        words={"duration_ms": sound.length_ms(words.samples, words.rate), "clips": clips, "sentences": uses},
        input_hash=_hash(voice, *(sentence.text for sentence in sentences)),
    )
    folder = f"stories/{story.public_id}/{voice.code}"
    narration.file.save(f"{folder}/story.m4a", ContentFile(sound.to_m4a(whole.samples, whole.rate)), save=False)
    narration.words_file.save(f"{folder}/words.m4a", ContentFile(sound.to_m4a(words.samples, words.rate)), save=False)
    narration.save()
    return narration


def join(parts: list[Spoken], gaps: list[int], lead_in: int, tail: int) -> Joined:
    """One sound out of many, with the given silences between them."""
    if len({part.rate for part in parts}) != 1:
        raise SpeechError("The parts have different sample rates.")
    rate = parts[0].rate
    samples, places = bytearray(sound.silence(lead_in, rate)), []
    for part, gap in zip(parts, [*gaps, tail], strict=True):
        places.append(sound.length_ms(samples, rate))
        samples += part.samples + sound.silence(gap, rate)
    return Joined(bytes(samples), rate, places)


def _speak_sentence(sentence: Sentence, voice: Voice, tts: TtsProvider) -> Spoken:
    result = tts.synthesize(sentence.text, voice)
    words = [token.text for token in sentence.tokens.all()]
    spoken = _spoken(result, words)
    audio = SentenceAudio(
        sentence=sentence,
        voice=voice,
        input_hash=_hash(voice, sentence.text),
        duration_ms=sound.length_ms(spoken.samples, spoken.rate),
        timings=spoken.times,
        timing_source=SentenceAudio.TimingSource.ENGINE,
    )
    name = f"sentences/{sentence.story.public_id}/{voice.code}/{sentence.index}.wav"
    audio.file.save(name, ContentFile(result.wav), save=False)
    audio.save()
    return spoken


def _record_word(form: str, voice: Voice, tts: TtsProvider) -> Spoken:
    """The word spoken alone; the recording is kept for the next story that has it."""
    known = WordRecording.objects.filter(voice=voice, pronunciation=form).first()
    if known and known.input_hash == _hash(voice, form):
        with known.file.open("rb") as file:
            samples, rate = sound.from_wav(file.read())
        return Spoken(samples, rate, [[0, 0, known.duration_ms]])
    result = tts.synthesize(form, voice)
    whole = _spoken(result, [form])
    _, start, end = whole.times[0]
    cut = slice(len(sound.silence(start, whole.rate)), len(sound.silence(end, whole.rate)))
    samples = whole.samples[cut]
    recording = known or WordRecording(voice=voice, pronunciation=form)
    recording.input_hash = _hash(voice, form)
    recording.duration_ms = sound.length_ms(samples, whole.rate)
    recording.file.save(f"words/{voice.code}/word.wav", ContentFile(sound.to_wav(samples, whole.rate)), save=False)
    recording.save()
    return Spoken(samples, whole.rate, [[0, 0, recording.duration_ms]])


def _spoken(result: SynthesisResult, words: list[str]) -> Spoken:
    if [word.text for word in result.words] != words:
        raise SpeechError(f"The voice spoke {[word.text for word in result.words]}, the text has {words}.")
    samples, rate = sound.from_wav(result.wav)
    return Spoken(samples, rate, [[index, word.start_ms, word.end_ms] for index, word in enumerate(result.words)])


def _moved(index: int, times: list[list[int]], by: int) -> dict:
    tokens = [[word, start + by, end + by] for word, start, end in times]
    return {"index": index, "start_ms": tokens[0][1], "end_ms": tokens[-1][2], "tokens": tokens}


def _pronunciation(word: str) -> str:
    return word.lower()


def _hash(voice: Voice, *texts: str) -> str:
    """What the sound depends on. The same hash means the sound need not be made again."""
    return hashlib.sha256(
        "\0".join([voice.provider, voice.provider_voice, str(voice.rate), *texts]).encode()
    ).hexdigest()
