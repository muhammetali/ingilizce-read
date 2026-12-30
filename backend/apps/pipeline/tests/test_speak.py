import pytest

from apps.audio.models import SentenceAudio, WordRecording
from apps.audio.tests.factories import make_voice
from apps.content.models import Token
from apps.pipeline import sound
from apps.pipeline.providers.base import SynthesisResult
from apps.pipeline.providers.fake import EDGE_MS, FakeTts
from apps.pipeline.samples import load_samples
from apps.pipeline.steps import speak
from apps.pipeline.steps.speak import SpeechError, speak_story

from .factories import make_written_story

pytestmark = pytest.mark.django_db
SAMPLE = next(sample for sample in load_samples() if sample.story["title"] == "The Wrong Bus")


@pytest.fixture
def story():
    return make_written_story(SAMPLE)


@pytest.fixture
def voice(story):
    return make_voice(language=story.language, provider_voice="hum-1")


class Listening(FakeTts):
    """Remembers what it was asked to say, and can change what comes back."""

    def __init__(self, change=lambda result: result):
        self.sentences, self.words, self.change = [], [], change

    def synthesize(self, text, words, voice):
        self.sentences.append((text, list(words)))
        return self.change(super().synthesize(text, words, voice))

    def record_word(self, pronunciation, voice):
        self.words.append(pronunciation)
        return FakeTts().record_word(pronunciation, voice)


def audio_of(story, index):
    return SentenceAudio.objects.get(sentence__story=story, sentence__index=index)


def test_a_sentence_is_stored_with_little_silence_and_the_times_of_its_words(story, voice):
    speak_story(story, voice, FakeTts())
    audio = audio_of(story, 0)
    with audio.file.open("rb") as file:
        samples, rate = sound.from_wav(file.read())
    assert audio.duration_ms == sound.length_ms(samples, rate)
    loud = sound.loud_windows(samples, rate)
    assert loud.index(True) * sound.WINDOW_MS == sound.KEEP_HEAD_MS
    assert loud[::-1].index(True) * sound.WINDOW_MS == sound.KEEP_TAIL_MS
    assert audio.timings[0][1] == sound.KEEP_HEAD_MS
    assert audio.timings[-1][2] == audio.duration_ms - sound.KEEP_TAIL_MS
    for _, start, end in audio.timings:
        heard = loud[start // sound.WINDOW_MS + 1 : end // sound.WINDOW_MS - 1]
        assert heard
        assert all(heard)
    assert (audio.timing_source, audio.needs_review) == ("engine", False)
    assert audio.pronunciations == ["deniz", "is", "new", "in", "the", "city"]


def test_a_voice_gets_the_respelled_word_and_the_learner_does_not(story, voice):
    word = story.sentences.get(index=0).tokens.get(index=2)
    Token.objects.filter(pk=word.pk).update(spoken_as="knew")
    tts = Listening()
    speak_story(story, voice, tts)
    assert tts.sentences[0] == ("Deniz is knew in the city.", ["Deniz", "is", "knew", "in", "the", "city"])
    assert audio_of(story, 0).pronunciations[2] == "knew"
    assert story.sentences.get(index=0).text == "Deniz is new in the city."


def test_only_what_is_new_is_spoken(story, voice):
    tts = Listening()
    speak_story(story, voice, tts)
    assert len(tts.sentences) == story.sentence_count
    assert len(tts.words) == len(set(tts.words)) == WordRecording.objects.count()

    tts = Listening()
    speak_story(story, voice, tts)
    assert (tts.sentences, tts.words) == ([], [])

    Token.objects.filter(sentence__index=0, index=2).update(spoken_as="knew")
    speak_story(story, voice, tts)
    assert [text for text, _ in tts.sentences] == ["Deniz is knew in the city."]
    assert tts.words == ["knew"]


@pytest.mark.parametrize("change", [{"rate": "0.90"}, {"provider_voice": "hum-2"}, {"accent": "x-OTHER"}])
def test_a_changed_voice_speaks_everything_again(story, voice, change, django_capture_on_commit_callbacks):
    speak_story(story, voice, FakeTts())
    counts = SentenceAudio.objects.count(), WordRecording.objects.count()
    old = WordRecording.objects.first().file
    for name, value in change.items():
        setattr(voice, name, value)
    voice.save()
    voice.refresh_from_db()
    tts = Listening()
    with django_capture_on_commit_callbacks(execute=True):
        speak_story(story, voice, tts)
    assert (len(tts.sentences), len(tts.words)) == counts
    assert (SentenceAudio.objects.count(), WordRecording.objects.count()) == counts
    assert not old.storage.exists(old.name)


def test_words_are_equally_loud(story, voice):
    speak_story(story, voice, FakeTts())
    recording = WordRecording.objects.first()
    with recording.file.open("rb") as file:
        samples, rate = sound.from_wav(file.read())
    before, after = (memoryview(data).cast("h").tolist() for data in (samples, sound.level(samples, rate)))
    assert after == pytest.approx(before, abs=2)
    assert recording.duration_ms == sound.length_ms(samples, rate)


def changed(**values):
    """Every sentence comes back with other values for its second word."""

    def change(result):
        times = list(result.times)
        times[1] = times[1]._replace(**values)
        return SynthesisResult(result.wav, times)

    return change


def reviewed(story, voice, change):
    lines = []
    speak_story(story, voice, Listening(change), log=lines.append)
    return audio_of(story, 0), audio_of(story, 1), lines


def test_a_word_that_sounds_otherwise_than_alone_is_for_a_person_to_judge(story, voice):
    Token.objects.filter(sentence__index=1, index=1).update(pos="VERB")
    first, second, lines = reviewed(story, voice, changed(is_different=True))
    # In the first sentence it is "is", which is always weaker there.
    assert (first.needs_review, second.needs_review) == (False, True)
    assert f"{voice}, 2. cümle: tek başına başka okunuyor: is" in lines


def test_a_verb_that_is_always_weaker_in_a_sentence_is_not_marked(story, voice):
    """ "She has a bag." was marked in every story, and nothing was wrong with it."""
    Token.objects.filter(sentence__index=1, index=1).update(text="Has", pos="VERB")
    _, second, lines = reviewed(story, voice, changed(is_different=True))
    assert not second.needs_review
    assert not [line for line in lines if line.startswith(f"{voice}, 2. cümle")]


def test_one_guessed_word_of_many_is_no_reason_to_listen(story, voice):
    first, _, _ = reviewed(story, voice, changed(is_guessed=True))
    assert (first.timing_source, first.needs_review) == ("interpolated", False)


def test_many_guessed_words_are(story, voice):
    def guess(result):
        return SynthesisResult(result.wav, [time._replace(is_guessed=True) for time in result.times])

    assert reviewed(story, voice, guess)[0].needs_review


def test_a_sound_before_the_first_word_is_noticed(story, voice):
    def late(result):
        return SynthesisResult(result.wav, [result.times[0]._replace(start_ms=EDGE_MS + 210), *result.times[1:]])

    first, _, lines = reviewed(story, voice, late)
    assert first.needs_review
    assert f"{voice}, 1. cümle: başında kelimeye ait olmayan bir ses var" in lines


def test_a_voice_without_a_time_for_every_word_is_refused(story, voice):
    tts = Listening(lambda result: SynthesisResult(result.wav, result.times[:-1]))
    with pytest.raises(SpeechError, match="5 times for the 6 words"):
        speak_story(story, voice, tts)
    assert not SentenceAudio.objects.exists()


def test_the_step_notices_a_new_spelling_and_a_new_voice(story, voice):
    job = type("Job", (), {"story": story})
    before = speak.STEP.inputs(job)
    Token.objects.filter(sentence__index=0, index=2).update(spoken_as="knew")
    respelled = speak.STEP.inputs(job)
    make_voice(language=story.language)
    assert before != respelled != speak.STEP.inputs(job)
