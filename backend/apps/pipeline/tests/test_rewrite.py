"""A person writes one sentence anew: the worker cuts, explains and speaks it, and leaves the others alone."""

import pytest
from django.core.exceptions import ValidationError

from apps.content.models import SentenceTranslation, Story, Token
from apps.curriculum.models import Lexeme
from apps.pipeline import worker
from apps.pipeline.models import Job, LlmCall
from apps.pipeline.providers.fake import FakeParser, FakeTts
from apps.pipeline.samples import load_samples
from apps.pipeline.services import approval_problems, start_checking, start_rewriting, start_speaking
from apps.pipeline.steps.rewrite import rewrite_sentence

from .factories import make_finished_story

pytestmark = pytest.mark.django_db
NEW = "Deniz woke up early last Saturday."


@pytest.fixture
def story():
    return make_finished_story(load_samples()[0])


def work(story):
    worker.Worker().work_once()
    job = story.jobs.first()
    assert (job.status, job.error) == (Job.Status.SUCCEEDED, "")
    story.refresh_from_db()


def explained(sentence):
    return [
        sentence.text,
        list(sentence.translations.values_list("text", "is_edited")),
        list(sentence.notes.values_list("text", flat=True)),
        [(token.text, token.lemma, token.glosses.get().gloss) for token in sentence.tokens.all()],
        [(chunk.start_token, chunk.end_token) for chunk in sentence.chunks.all()],
        list(sentence.audios.values_list("input_hash", "file")),
    ]


def test_only_the_new_sentence_is_explained_and_spoken_again(story, monkeypatch):
    spoken, synthesize = [], FakeTts.synthesize
    monkeypatch.setattr(FakeTts, "synthesize", lambda *args: spoken.append(args[1]) or synthesize(*args))
    others = [explained(sentence) for sentence in story.sentences.all()[1:]]
    narration, words = story.narrations.get().input_hash, story.word_count
    questions = list(story.questions.values_list("prompt", flat=True))

    job = start_rewriting(story.sentences.first(), f"  {NEW} ")
    work(story)
    first = story.sentences.first()
    assert first.text == NEW
    assert [token.text for token in first.tokens.all()] == ["Deniz", "woke", "up", "early", "last", "Saturday"]
    assert first.tokens.get(index=1).lemma == "wake"
    assert first.translations.count() == 1
    assert all(token.glosses.count() == 1 for token in first.tokens.all())
    assert [explained(sentence) for sentence in story.sentences.all()[1:]] == others
    assert list(story.questions.values_list("prompt", flat=True)) == questions
    assert story.word_count == words
    assert spoken.count(NEW) == 1
    assert len([text for text in spoken if " " in text]) == 1
    assert story.narrations.get().input_hash != narration
    assert LlmCall.objects.filter(job=job).count() == 1
    assert not [problem for problem in approval_problems(story) if "ses" in problem]


def test_a_word_that_only_the_old_sentence_had_leaves_the_dictionary(story):
    first = story.sentences.first()
    elsewhere = Token.objects.filter(sentence__story=story).exclude(sentence=first)
    only_here = set(Lexeme.objects.filter(tokens__sentence=first).exclude(tokens__in=elsewhere))
    assert {word.lemma for word in only_here} >= {"last", "early"}
    rewrite_sentence(first, "Deniz woke up.", FakeParser())
    assert not Lexeme.objects.filter(lemma__in=("last", "early")).exists()
    assert not Lexeme.objects.filter(tokens__isnull=True).exists()


def test_a_sentence_that_cannot_be_put_in_place_adds_no_word_to_the_dictionary(story):
    Story.objects.filter(pk=story.pk).update(status=Story.Status.APPROVED)
    with pytest.raises(ValidationError, match="önce incelemeye geri alın"):
        rewrite_sentence(story.sentences.first(), "The bus stops.", FakeParser())
    assert not Lexeme.objects.filter(lemma="bus").exists()


def test_a_longer_sentence_changes_the_number_of_words(story):
    words = story.word_count
    start_rewriting(story.sentences.first(), "Last Saturday, Deniz woke up early and looked for her keys.")
    work(story)
    assert story.word_count == words + 5


@pytest.mark.parametrize(
    ("text", "reason"),
    [
        ("Last Saturday, Deniz woke up early.", "değişmedi"),
        ("...", "kelime yok"),
        ("", "kelime yok"),
        ("Deniz woke up early on Saturday. She looked for her keys.", "bir cümleden uzun"),
    ],
)
def test_what_is_not_one_new_sentence_is_refused_at_once(story, text, reason):
    with pytest.raises(ValidationError, match=reason):
        start_rewriting(story.sentences.first(), text)
    assert not story.jobs.exists()


@pytest.mark.parametrize(
    "start", [lambda story: start_rewriting(story.sentences.first(), NEW), start_speaking, start_checking]
)
def test_an_approved_story_is_not_touched(story, start):
    type(story).objects.filter(pk=story.pk).update(status="approved")
    with pytest.raises(ValidationError, match="önce incelemeye geri alın"):
        start(story)


def test_a_correction_in_another_sentence_survives(story):
    other = SentenceTranslation.objects.get(sentence=story.sentences.last())
    SentenceTranslation.objects.filter(pk=other.pk).update(text="Benim çevirim", is_edited=True)
    start_rewriting(story.sentences.first(), NEW)
    work(story)
    other.refresh_from_db()
    assert (other.text, other.is_edited) == ("Benim çevirim", True)


def test_the_story_can_be_checked_and_spoken_again_on_request(story):
    start_checking(story)
    work(story)
    assert story.validation_reports.count() == 2
    start_speaking(story)
    work(story)
