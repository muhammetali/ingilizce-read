from itertools import pairwise

import pytest

from apps.audio.models import SentenceAudio, WordRecording
from apps.audio.tests.factories import make_voice
from apps.pipeline import sound
from apps.pipeline.models import Job
from apps.pipeline.providers.fake import FakeTts
from apps.pipeline.samples import load_samples
from apps.pipeline.steps import assemble
from apps.pipeline.steps.assemble import (
    LEAD_IN_MS,
    PARAGRAPH_GAP_MS,
    SENTENCE_GAP_MS,
    TAIL_MS,
    AssemblyError,
    Part,
    assemble_story,
    join,
)
from apps.pipeline.steps.speak import speak_story
from apps.pipeline.worker import run_now

from .factories import make_written_story

pytestmark = pytest.mark.django_db
SAMPLE = next(sample for sample in load_samples() if sample.story["title"] == "The Wrong Bus")


@pytest.fixture
def story():
    return make_written_story(SAMPLE)


@pytest.fixture
def voice(story):
    voice = make_voice(language=story.language, provider_voice="hum-1")
    speak_story(story, voice, FakeTts())
    return voice


def heard(file):
    with file.open("rb") as opened:
        return memoryview(sound.from_m4a(opened.read())).cast("h")


def loudest(samples, start, end):
    return max(map(abs, samples[start * sound.OUTPUT_RATE // 1000 : end * sound.OUTPUT_RATE // 1000]))


def test_every_word_of_the_story_sounds_at_its_time(story, voice):
    narration = assemble_story(story, voice)
    samples = heard(narration.file)
    assert len(samples) * 1000 / sound.OUTPUT_RATE == pytest.approx(narration.duration_ms, abs=50)
    for sentence in narration.timings:
        for _, start, end in sentence["tokens"]:
            assert loudest(samples, start + 20, end - 20) > 1000
        assert loudest(samples, sentence["end_ms"] + 40, sentence["end_ms"] + 200) < 100


def test_sentences_are_apart_and_paragraphs_further(story, voice):
    narration = assemble_story(story, voice)
    paragraphs = [sentence.paragraph_index for sentence in story.sentences.all()]
    assert narration.timings[0]["start_ms"] == LEAD_IN_MS + sound.KEEP_HEAD_MS
    around = sound.KEEP_HEAD_MS + sound.KEEP_TAIL_MS
    for before, after in pairwise(narration.timings):
        same = paragraphs[before["index"]] == paragraphs[after["index"]]
        gap = SENTENCE_GAP_MS if same else PARAGRAPH_GAP_MS
        assert after["start_ms"] - before["end_ms"] == pytest.approx(gap + around, abs=1)
    assert narration.duration_ms == pytest.approx(narration.timings[-1]["end_ms"] + sound.KEEP_TAIL_MS + TAIL_MS, abs=1)


def test_a_story_is_as_loud_as_every_other(story, voice):
    narration = assemble_story(story, voice)
    with narration.file.open("rb") as file:
        samples = sound.from_m4a(file.read())
    assert sound.story_gain(samples, sound.OUTPUT_RATE) == pytest.approx(0, abs=0.5)


def test_every_word_has_a_clip_that_starts_and_ends_in_silence(story, voice):
    narration = assemble_story(story, voice)
    clips, uses = narration.words["clips"], narration.words["sentences"]
    assert [len(sentence) for sentence in uses] == [len(forms) for _, forms in SAMPLE.words]
    assert {clip for sentence in uses for clip in sentence} == set(range(len(clips)))
    samples = heard(narration.words_file)
    for start, end in clips:
        assert loudest(samples, start, end) > 1000
        assert loudest(samples, start, start + 20) < 100
        assert loudest(samples, end - 20, end) < 100


def test_the_same_recordings_are_put_together_once(story, voice, monkeypatch):
    first = assemble_story(story, voice)
    assert assemble_story(story, voice).updated_at == first.updated_at
    story.sentences.filter(index=1).update(paragraph_index=1)
    assert assemble_story(story, voice).updated_at > first.updated_at
    assert story.narrations.count() == 1


def test_a_sentence_that_was_spoken_again_is_in_the_new_story_and_the_old_files_are_gone(story, voice):
    run_now(Job.Kind.SYNTHESIZE_STORY, story)
    before = story.narrations.get()
    word = story.sentences.get(index=0).tokens.get(index=2)
    word.spoken_as = "knew"
    word.save()
    run_now(Job.Kind.SYNTHESIZE_STORY, story)
    after = story.narrations.get()
    assert after.input_hash != before.input_hash
    storage, folder = after.file.storage, f"stories/{story.public_id}/{voice.code}"
    named = {audio.file.name for audio in SentenceAudio.objects.all()} | {after.file.name, after.words_file.name}
    assert {f"{folder}/{name}" for name in storage.listdir(folder)[1]} == named
    assert before.file.name not in named


def test_nothing_is_put_together_while_a_part_is_missing(story, voice):
    WordRecording.objects.filter(pronunciation="city").delete()
    with pytest.raises(AssemblyError, match="has not recorded these words: city"):
        assemble_story(story, voice)
    SentenceAudio.objects.filter(sentence__index=3).delete()
    with pytest.raises(AssemblyError, match="has recorded"):
        assemble_story(story, voice)
    assert not story.narrations.exists()


@pytest.mark.parametrize(
    ("change", "message"),
    [
        (lambda samples, rate: sound.silence(sound.length_ms(samples, rate), rate), "Nothing is heard between"),
        (lambda samples, rate: sound.silence(200, rate) + samples, "ms long and not"),
        (lambda samples, rate: samples[len(sound.silence(200, rate)) :] + sound.silence(200, rate), "sound between"),
    ],
)
def test_a_file_that_does_not_sound_like_its_times_is_refused(story, voice, monkeypatch, change, message):
    encode = sound.to_m4a
    monkeypatch.setattr(sound, "to_m4a", lambda samples, rate, gain=0: encode(change(samples, rate), rate, gain))
    with pytest.raises(AssemblyError, match=message):
        assemble_story(story, voice)
    assert not story.narrations.exists()


def test_parts_of_different_rates_do_not_go_together():
    parts = [Part(sound.silence(100, rate), rate) for rate in (24_000, 44_100)]
    with pytest.raises(AssemblyError, match="sample rates"):
        join(parts, [100], 100, 100)


@pytest.mark.parametrize(("words", "is_usual"), [(1, False), (130, True), (400, False)])
def test_the_log_tells_an_unusual_speed(story, voice, words, is_usual):
    narration = assemble_story(story, voice)
    story.word_count = round(words * narration.duration_ms / 60_000)
    story.save()
    job = run_now(Job.Kind.SYNTHESIZE_STORY, story)
    assert ("(alışılmışın dışında)" not in job.steps.get(step=assemble.STEP.name).log) == is_usual
