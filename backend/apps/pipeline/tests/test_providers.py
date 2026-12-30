import sys

import pytest

from apps.audio.tests.factories import make_voice
from apps.curriculum.tests.factories import make_language
from apps.pipeline import sound
from apps.pipeline.answers import Explanation, Questions, StoryDraft
from apps.pipeline.language.sentences import split_sentences
from apps.pipeline.language.tokenize import tokenize
from apps.pipeline.models import LlmCall
from apps.pipeline.providers import llm_provider, parser, tts_provider
from apps.pipeline.providers.base import ProviderMisconfigured, ProviderRejected
from apps.pipeline.samples import load_samples

SAMPLES = load_samples()
sample_stories = pytest.mark.parametrize("sample", SAMPLES, ids=lambda sample: sample.story["title"])


@pytest.fixture
def voice(db):
    return make_voice(language=make_language(code="en"), provider_voice="hum-1")


@sample_stories
def test_the_fake_model_writes_the_story_the_note_asks_for(sample):
    answer = llm_provider().generate(
        system="", user=f"Write this: {sample.brief}", schema=StoryDraft, purpose=LlmCall.Purpose.STORY
    )
    assert answer.parsed.title == sample.story["title"]


@sample_stories
def test_the_fake_model_explains_the_story_it_is_shown(sample):
    explanation, questions = (
        llm_provider()
        .generate(system="", user=sample.words[0][0], schema=schema, purpose=LlmCall.Purpose.ANNOTATION)
        .parsed
        for schema in (Explanation, Questions)
    )
    assert len(explanation.sentences) == len(sample.words)
    assert questions.title == sample.annotation["title"]


@sample_stories
def test_a_sample_agrees_with_our_own_word_boundaries(sample):
    language, longest = sample.course.split("-")[0], {"A1": 10, "A2": 14}[sample.unit["level"]]
    sentences = [s for text in sample.story["paragraphs"] for s in split_sentences(text, language, longest)]
    assert sentences == [sentence for sentence, _ in sample.words]
    for sentence, forms in sample.words:
        assert len(tokenize(sentence, language)) == len(forms), sentence


def test_the_fake_model_refuses_what_it_does_not_know():
    ask = llm_provider().generate
    with pytest.raises(ProviderRejected):
        ask(system="", user="A story about a dragon", schema=StoryDraft, purpose=LlmCall.Purpose.STORY)


def test_the_fake_model_has_nothing_better_when_it_is_asked_to_repair():
    first, repaired = (
        llm_provider().generate(system="", user=SAMPLES[0].brief, schema=StoryDraft, purpose=purpose).parsed
        for purpose in (LlmCall.Purpose.STORY, LlmCall.Purpose.REPAIR)
    )
    assert first == repaired


def test_the_fake_parser_knows_the_sentences_of_the_samples_only():
    sentence, forms = SAMPLES[0].words[0]
    [parsed] = parser().parse([sentence], "en")
    assert [[token.lemma, token.pos] for token in parsed] == forms
    assert [sentence[token.start : token.end] for token in parsed] == [token.text for token in parsed]
    with pytest.raises(ProviderRejected, match="A dragon sleeps"):
        parser().parse([sentence, "A dragon sleeps."], "en")


def test_the_fake_voice_hums_one_tone_for_every_word(voice):
    result = tts_provider().synthesize("Don't worry, Deniz.", voice)
    assert [word.text for word in result.words] == ["Don't", "worry", "Deniz"]
    samples, rate = sound.from_wav(result.wav)

    def loudest(start, end):
        part = memoryview(samples)[len(sound.silence(start, rate)) : len(sound.silence(end, rate))].cast("h")
        return max(map(abs, part))

    for word in result.words:
        assert loudest(word.start_ms, word.end_ms) > 1000
        assert loudest(word.end_ms, word.end_ms + 50) == 0
    assert tts_provider().synthesize("Don't worry, Deniz.", voice) == result


def test_two_voices_sound_different(voice):
    other = make_voice(language=voice.language, provider_voice="hum-2")
    assert tts_provider().synthesize("Yes.", voice).wav != tts_provider().synthesize("Yes.", other).wav


def test_a_text_without_words_cannot_be_spoken(voice):
    with pytest.raises(ProviderRejected):
        tts_provider().synthesize("...", voice)


def test_a_provider_that_is_not_there_is_an_error(settings):
    settings.TTS_PROVIDER = "azure"
    with pytest.raises(ProviderMisconfigured):
        tts_provider()


@pytest.mark.parametrize(
    ("setting", "name", "library", "module", "ask"),
    [
        ("PARSER_PROVIDER", "spacy", "spacy", "spacy_parser", parser),
        ("LLM_PROVIDER", "anthropic", "anthropic", "anthropic_llm", llm_provider),
    ],
)
def test_the_image_of_the_web_server_has_no_such_library(settings, monkeypatch, setting, name, library, module, ask):
    setattr(settings, setting, name)
    monkeypatch.setitem(sys.modules, library, None)
    monkeypatch.delitem(sys.modules, f"apps.pipeline.providers.{module}", raising=False)
    with pytest.raises(ProviderMisconfigured, match="image of the worker"):
        ask()
