"""The sounds that a story is put together from: every sentence, and every word alone, in all voices."""

import hashlib
from collections.abc import Callable
from typing import NamedTuple

from django.core.files.base import ContentFile
from django.db import transaction

from apps.audio.models import SentenceAudio, Voice, WordRecording
from apps.audio.selectors import required_voices
from apps.content.models import Sentence, Story, Token
from apps.curriculum.models import PartOfSpeech
from apps.pipeline import sound
from apps.pipeline.errors import ProductionError
from apps.pipeline.language.rules import rules_of
from apps.pipeline.language.speech import speech_form, speech_text
from apps.pipeline.models import Job
from apps.pipeline.providers import tts_provider
from apps.pipeline.providers.base import TtsProvider, WordTime

from .base import Context, Step

VERSION = 1
"""Raise it when sounds that exist must be made again, because this code makes them otherwise now."""
MAX_GUESSED = 0.2
"""With a larger share of guessed times somebody has to listen."""
MAX_LATE_MS = 200
"""A voice reports a word a little later than it is heard. More than this is a sound that belongs to no word."""
MEANINGFUL = {PartOfSpeech.NOUN, PartOfSpeech.VERB, PartOfSpeech.ADJ, PartOfSpeech.ADV}
"""Words like "to" and "is" are weaker in a sentence than alone. These are not, but for the weak words of a language."""


class SpeechError(ProductionError):
    """The voice did not speak the text that it was given."""

    panel_text = "Ses, metindeki kelimelerle örtüşmüyor."


def speak_story(
    story: Story,
    voice: Voice,
    tts: TtsProvider,
    beat: Callable[[], None] = lambda: None,
    log: Callable[[str], None] = lambda line: None,
) -> None:
    """Record what is missing or was made from another text. `beat` is called often, because this can take minutes."""
    new_sentences, words = 0, {}
    for sentence in story.sentences.prefetch_related("tokens"):
        beat()
        audio, is_new = _speak_sentence(sentence, voice, tts, log)
        new_sentences += is_new
        words |= dict.fromkeys(audio.pronunciations)
    new_words = 0
    for pronunciation in words:
        beat()
        new_words += _record_word(pronunciation, voice, tts)
    log(f"{voice}: {new_sentences} cümle ve {new_words} kelime seslendirildi")


def unspoken(story: Story, voice: Voice) -> list[int]:
    """The numbers of the sentences that this voice has not spoken yet the way they are now."""
    known = dict(SentenceAudio.objects.filter(sentence__story=story, voice=voice).values_list("sentence", "input_hash"))
    return [
        sentence.index
        for sentence in story.sentences.prefetch_related("tokens")
        if known.get(sentence.pk) != _script(sentence, voice).input_hash
    ]


def voice_hash(voice: Voice, *texts: str) -> str:
    """What a sound depends on. The same hash means it need not be made again."""
    values = [str(VERSION), voice.provider, voice.provider_voice, voice.accent, f"{voice.rate:.2f}", *texts]
    return hashlib.sha256("\0".join(values).encode()).hexdigest()


class _Script(NamedTuple):
    """What a voice is given to say."""

    text: str
    words: list[str]
    input_hash: str


def _script(sentence: Sentence, voice: Voice) -> _Script:
    tokens, code = sentence.tokens.all(), voice.language.code
    respelled = [(token.start, token.end, token.spoken_as) for token in tokens if token.spoken_as]
    text = speech_text(sentence.text, respelled, code)
    words = [token.spoken_as or speech_form(token.text, code) for token in tokens]
    return _Script(text, words, voice_hash(voice, text, *words))


def _speak_sentence(
    sentence: Sentence, voice: Voice, tts: TtsProvider, log: Callable[[str], None]
) -> tuple[SentenceAudio, bool]:
    """The sound, and whether it is new."""
    tokens, (text, words, input_hash) = list(sentence.tokens.all()), _script(sentence, voice)
    known = sentence.audios.filter(voice=voice).first()
    if known and known.input_hash == input_hash:
        return known, False

    result = tts.synthesize(text, words, voice)
    if len(result.times) != len(words):
        raise SpeechError(f"The voice gave {len(result.times)} times for the {len(words)} words of {text!r}.")
    samples, rate = sound.from_wav(result.wav)
    samples, earlier = sound.trim(samples, rate)
    duration = sound.length_ms(samples, rate)
    times, is_clean = _heard([_moved(time, earlier, duration) for time in result.times], duration)
    weak = rules_of(voice.language.code).weak_words
    unsure = [
        token.text
        for token, time in zip(tokens, times, strict=True)
        if time.is_different and token.pos in MEANINGFUL and token.text.lower() not in weak
    ]
    guessed = sum(time.is_guessed for time in times)
    if unsure:
        log(f"{voice}, {sentence.index + 1}. cümle: tek başına başka okunuyor: {', '.join(unsure)}")
    if not is_clean:
        log(f"{voice}, {sentence.index + 1}. cümle: başında kelimeye ait olmayan bir ses var")
    audio = known or SentenceAudio(sentence=sentence, voice=voice)
    audio.input_hash = input_hash
    audio.duration_ms = duration
    audio.timings = [[index, time.start_ms, time.end_ms] for index, time in enumerate(times)]
    audio.timing_source = SentenceAudio.TimingSource.INTERPOLATED if guessed else SentenceAudio.TimingSource.ENGINE
    audio.pronunciations = [tts.pronunciation(word, voice) for word in words]
    audio.needs_review = bool(unsure) or not is_clean or guessed > MAX_GUESSED * len(times)
    name = f"stories/{sentence.story.public_id}/{voice.code}/sentence-{sentence.index}.wav"
    audio.file.save(name, ContentFile(sound.to_wav(samples, rate)), save=False)
    audio.save()
    return audio, True


def _moved(time: WordTime, earlier: int, duration: int) -> WordTime:
    start, end = (min(max(value - earlier, 0), duration) for value in (time.start_ms, time.end_ms))
    return time._replace(start_ms=start, end_ms=end)


def _heard(times: list[WordTime], duration: int) -> tuple[list[WordTime], bool]:
    """At its two ends the silence shows better than the voice says where the sentence starts and ends."""
    start, end = sound.KEEP_HEAD_MS, duration - sound.KEEP_TAIL_MS
    if times[0].start_ms - start > MAX_LATE_MS:
        return times, False
    times = [times[0]._replace(start_ms=min(start, times[0].end_ms)), *times[1:]]
    return [*times[:-1], times[-1]._replace(end_ms=max(end, times[-1].start_ms))], True


def _record_word(pronunciation: str, voice: Voice, tts: TtsProvider) -> bool:
    """Whether the word had to be recorded. The next story that has it finds it here."""
    input_hash = voice_hash(voice, pronunciation)
    known = WordRecording.objects.filter(voice=voice, pronunciation=pronunciation).first()
    if known and known.input_hash == input_hash:
        return False
    samples, rate = sound.from_wav(tts.record_word(pronunciation, voice))
    samples, _ = sound.trim(samples, rate)
    recording = known or WordRecording(voice=voice, pronunciation=pronunciation)
    old = recording.file.name
    recording.input_hash = input_hash
    recording.duration_ms = sound.length_ms(samples, rate)
    recording.file.save(
        f"words/{voice.code}/{input_hash[:16]}.wav",
        ContentFile(sound.to_wav(sound.level(samples, rate), rate)),
        save=False,
    )
    recording.save()
    if old:
        transaction.on_commit(lambda: recording.file.storage.delete(old))
    return True


def _run(context: Context) -> None:
    story = context.job.story
    for voice in required_voices(story):
        speak_story(story, voice, tts_provider(voice), context.beat, context.log)


def _inputs(job: Job) -> object:
    story = job.story
    words = Token.objects.filter(sentence__story=story).order_by("sentence__index", "index")
    return [
        [voice_hash(voice) for voice in required_voices(story)],
        list(story.sentences.values_list("text", flat=True)),
        [list(word) for word in words.values_list("text", "spoken_as")],
    ]


STEP = Step("speak", _run, _inputs)
