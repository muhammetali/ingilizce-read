from itertools import pairwise

import pytest

from apps.audio.models import WordRecording
from apps.audio.tests.factories import make_voice
from apps.content.models import Story
from apps.curriculum.models import BannedTerm, Lexeme, LexemeGloss
from apps.curriculum.tests.factories import make_language, make_level, make_unit
from apps.pipeline import sound
from apps.pipeline.answers import StoryAnnotation
from apps.pipeline.language.words import WordForm
from apps.pipeline.providers.base import LlmResult, SynthesisResult
from apps.pipeline.providers.fake import FakeLlm, FakeParser, FakeTts
from apps.pipeline.samples import load_samples
from apps.pipeline.steps.annotate import AnnotationError, annotate_story
from apps.pipeline.steps.check import check_story
from apps.pipeline.steps.speak import (
    LEAD_IN_MS,
    PARAGRAPH_GAP_MS,
    SENTENCE_GAP_MS,
    TAIL_MS,
    SpeechError,
    speak_story,
)
from apps.pipeline.steps.write import _lexeme, write_story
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
def turkish():
    return make_language(code="tr")


@pytest.fixture
def voice(story):
    return make_voice(language=story.language, provider_voice="hum-1")


class Answers:
    """A model that gives the sample's explanation after a change."""

    def __init__(self, change):
        self.change = change

    def generate(self, *, schema, **_):
        parsed = StoryAnnotation.model_validate(SAMPLE.annotation)
        self.change(parsed)
        return LlmResult(parsed)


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


def lexeme_of(lemma, pos, language):
    form = WordForm(lemma, pos, is_contraction=False)
    return _lexeme(form, language)


def test_a_new_word_becomes_a_dictionary_word_of_unknown_level(story):
    run = lexeme_of("run", "VERB", story.language)
    assert (run.key, run.level, run.source) == ("run|VERB", None, Lexeme.FROM_STORY)
    assert lexeme_of("run", "VERB", story.language) == run


def test_a_listed_word_wins_over_what_the_parser_took_it_for(story):
    listed = Lexeme.objects.create(
        language=story.language, lemma="cook", pos="VERB", level=story.unit.level, source="list"
    )
    assert lexeme_of("cook", "NOUN", story.language) == listed


def test_a_word_from_another_story_does_not_stand_for_its_namesake(story):
    book = lexeme_of("book", "NOUN", story.language)
    assert lexeme_of("book", "VERB", story.language) != book


@pytest.mark.parametrize(("lemma", "pos"), [("Deniz", "PROPN"), ("8:30", "NUM")])
def test_names_and_numbers_in_digits_are_no_dictionary_words(story, lemma, pos):
    assert lexeme_of(lemma, pos, story.language) is None
    assert not Lexeme.objects.exists()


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


# Explaining


def test_an_explained_story_has_meanings_translations_chunks_and_questions(written, turkish):
    annotate_story(written, turkish, FakeLlm())
    assert written.texts.get().title == "Yanlış Otobüs"
    for sentence in written.sentences.all():
        assert sentence.translations.count() == 1
        assert all(token.glosses.count() == 1 for token in sentence.tokens.all())
    chunk = written.sentences.get(index=5).chunks.get()
    assert (chunk.start_token, chunk.end_token, chunk.glosses.get().gloss) == (2, 3, "-e bakıyor")
    assert written.questions.count() == 3
    assert LexemeGloss.objects.get(lexeme__lemma="and", language=turkish).gloss == "ve"


def test_a_dictionary_word_keeps_the_meaning_it_already_has(written, turkish):
    LexemeGloss.objects.create(lexeme=Lexeme.objects.get(lemma="and"), language=turkish, gloss="ile")
    annotate_story(written, turkish, FakeLlm())
    assert LexemeGloss.objects.get(lexeme__lemma="and", language=turkish).gloss == "ile"


@pytest.mark.parametrize(
    ("change", "message"),
    [
        (lambda a: a.sentences.pop(), "each must be there once"),
        (lambda a: a.sentences[2].tokens.pop(), "Sentence 2 has the words"),
        (lambda a: setattr(a.sentences[5].chunks[0], "end", 99), "chunk 2-99"),
        (lambda a: setattr(a.sentences[5].chunks[0], "end", 2), "chunk 2-2"),
        (lambda a: a.sentences[5].chunks.append(a.sentences[5].chunks[0]), "chunk 2-3"),
        (lambda a: a.questions[0].options.pop(), "Question 0 needs 3 different options"),
        (lambda a: a.questions[0].options.__setitem__(0, a.questions[0].options[1]), "different options"),
        (lambda a: a.questions[1].options_support.pop(), "Question 1: every option needs its translation"),
        (lambda a: setattr(a.questions[0], "answer", 3), "the answer is not one of the options"),
        (lambda a: setattr(a.questions[0], "evidence_sentence", 50), "there is no sentence 50"),
        (lambda a: a.lexemes.pop(), "dictionary form"),
    ],
)
def test_an_explanation_that_does_not_fit_is_refused_and_leaves_nothing(written, turkish, change, message):
    with pytest.raises(AnnotationError, match=message):
        annotate_story(written, turkish, Answers(change))
    assert not written.texts.exists()
    assert not written.questions.exists()


def test_explaining_again_takes_the_place_of_the_first_time(written, turkish):
    annotate_story(written, turkish, FakeLlm())
    annotate_story(written, turkish, FakeLlm())
    assert written.texts.count() == 1
    assert written.questions.count() == 3
    assert written.sentences.get(index=5).chunks.count() == 1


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
