from itertools import pairwise

import pytest

from apps.audio.models import WordRecording
from apps.audio.tests.factories import make_voice
from apps.content.models import Story
from apps.curriculum.models import BannedTerm, Lexeme
from apps.curriculum.tests.factories import make_language, make_level, make_unit
from apps.pipeline import sound
from apps.pipeline.providers.base import SynthesisResult
from apps.pipeline.providers.fake import FakeLlm, FakeParser, FakeTts
from apps.pipeline.samples import load_samples
from apps.pipeline.steps.check import check_story
from apps.pipeline.steps.speak import (
    LEAD_IN_MS,
    PARAGRAPH_GAP_MS,
    SENTENCE_GAP_MS,
    TAIL_MS,
    SpeechError,
    speak_story,
)
from apps.pipeline.steps.write import write_story
from apps.pipeline.tests.factories import make_calls

pytestmark = pytest.mark.django_db
SAMPLE = next(sample for sample in load_samples() if sample.story["title"] == "The Wrong Bus")


@pytest.fixture
def story():
    level = make_level(language=make_language(code="en"), max_sentence_words=10)
    return Story.objects.create(unit=make_unit(level=level), order=1, title="-", brief=SAMPLE.brief)


@pytest.fixture
def written(story):
    write_story(story, make_calls(FakeLlm()), FakeParser())
    return story


@pytest.fixture
def voice(story):
    return make_voice(language=story.language, provider_voice="hum-1")


# Writing


def test_a_written_story_has_its_sentences_paragraphs_and_words(written):
    assert written.title == "The Wrong Bus"
    sentences = list(written.sentences.all())
    assert [sentence.text for sentence in sentences] == [text for text, _ in SAMPLE.words]
    assert sentences[-1].paragraph_index == len(SAMPLE.story["paragraphs"]) - 1
    assert written.word_count == sum(len(forms) for _, forms in SAMPLE.words)


def test_names_have_no_dictionary_word_and_other_words_share_theirs(written):
    first = written.sentences.first()
    deniz, verb = first.tokens.all()[:2]
    assert (deniz.lemma, deniz.lexeme) == ("Deniz", None)
    assert (verb.text, verb.lexeme.key) == ("is", "be|AUX")
    assert Lexeme.objects.filter(lemma="be", pos="AUX").count() == 1


# Checking


def test_the_report_tells_what_a_reader_of_the_level_does_not_know(written):
    report = check_story(written, FakeParser())
    assert not report.passed
    [coverage] = [issue for issue in report.issues if issue["code"] == "coverage"]
    assert (coverage["severity"], coverage["sentence_index"]) == ("error", None)
    assert report.metrics["words"] == written.word_count
    assert "bus|NOUN" in report.metrics["unknown_level"]


def test_with_known_words_only_the_story_passes(written):
    level = written.unit.level
    Lexeme.objects.update(level=level)
    type(level).objects.filter(pk=level.pk).update(max_sentence_words=20, max_avg_sentence_words=20, max_words=500)
    report = check_story(Story.objects.get(pk=written.pk), FakeParser())
    assert report.passed, report.issues
    assert written.validation_reports.latest() == report


def test_only_active_terms_are_banned(written):
    for term, is_active in (("bus", True), ("ticket", False)):
        BannedTerm.objects.create(language=written.language, term=term, is_active=is_active)
    banned = [issue for issue in check_story(written, FakeParser()).issues if issue["code"] == "banned_terms"]
    assert banned
    assert all("bus" in issue["message"].lower() for issue in banned)


# Speaking


def test_every_word_of_the_story_sounds_at_its_time(written, voice):
    narration = speak_story(written, voice, FakeTts())
    with narration.file.open("rb") as file:
        heard = memoryview(sound.from_m4a(file.read())).cast("h")
    assert len(heard) * 1000 / sound.OUTPUT_RATE == pytest.approx(narration.duration_ms, abs=50)

    def loudest(start, end):
        return max(map(abs, heard[start * sound.OUTPUT_RATE // 1000 : end * sound.OUTPUT_RATE // 1000]))

    for sentence in narration.timings:
        for _, start, end in sentence["tokens"]:
            assert loudest(start + 20, end - 20) > 1000
        assert loudest(sentence["end_ms"] + 40, sentence["end_ms"] + 200) < 100


def test_sentences_are_apart_and_paragraphs_further(written, voice):
    narration = speak_story(written, voice, FakeTts())
    audio = {a.sentence.index: a for a in voice_audios(written)}
    paragraphs = [sentence.paragraph_index for sentence in written.sentences.all()]
    first = narration.timings[0]
    assert first["start_ms"] == LEAD_IN_MS + audio[0].timings[0][1]
    for before, after in pairwise(narration.timings):
        i = before["index"]
        rest = audio[i].duration_ms - audio[i].timings[-1][2] + audio[i + 1].timings[0][1]
        gap = SENTENCE_GAP_MS if paragraphs[i] == paragraphs[i + 1] else PARAGRAPH_GAP_MS
        assert after["start_ms"] - before["end_ms"] == rest + gap
    last = audio[len(paragraphs) - 1]
    assert narration.duration_ms == narration.timings[-1]["end_ms"] + last.duration_ms - last.timings[-1][2] + TAIL_MS


def test_speaking_again_takes_the_place_of_the_first_time(written, voice):
    speak_story(written, voice, FakeTts())
    speak_story(written, voice, FakeTts())
    assert written.narrations.count() == 1
    assert len(voice_audios(written)) == written.sentence_count


def voice_audios(story):
    return [audio for sentence in story.sentences.all() for audio in sentence.audios.all()]


def test_every_word_has_a_recording_that_starts_and_ends_in_silence(written, voice):
    narration = speak_story(written, voice, FakeTts())
    clips, uses = narration.words["clips"], narration.words["sentences"]
    assert [len(sentence) for sentence in uses] == [len(forms) for _, forms in SAMPLE.words]
    assert {clip for sentence in uses for clip in sentence} == set(range(len(clips)))
    with narration.words_file.open("rb") as file:
        heard = memoryview(sound.from_m4a(file.read())).cast("h")
    for start, end in clips:
        clip = heard[start * sound.OUTPUT_RATE // 1000 : end * sound.OUTPUT_RATE // 1000]
        edge = 20 * sound.OUTPUT_RATE // 1000
        assert max(map(abs, clip)) > 1000
        assert max(map(abs, clip[:edge])) < 100
        assert max(map(abs, clip[-edge:])) < 100


def test_a_word_is_recorded_once_and_again_when_the_voice_changes(written, voice):
    class Counting(FakeTts):
        asked: list[str]

        def synthesize(self, text, voice):
            self.asked.append(text)
            return super().synthesize(text, voice)

    tts = Counting()
    tts.asked = []
    speak_story(written, voice, tts)
    words = WordRecording.objects.count()
    assert len(tts.asked) == written.sentence_count + words
    assert len(set(tts.asked)) == len(tts.asked)

    def again():
        written.narrations.all().delete()
        for audio in voice_audios(written):
            audio.delete()
        tts.asked = []
        speak_story(written, voice, tts)
        return len(tts.asked)

    assert again() == written.sentence_count
    voice.provider_voice = "hum-2"
    voice.save()
    assert again() == written.sentence_count + words
    assert WordRecording.objects.count() == words


def test_a_voice_that_speaks_other_words_is_refused(written, voice):
    class Mumbling(FakeTts):
        def synthesize(self, text, voice):
            result = super().synthesize(text, voice)
            return SynthesisResult(result.wav, result.words[:-1])

    with pytest.raises(SpeechError):
        speak_story(written, voice, Mumbling())
    assert not written.narrations.exists()
