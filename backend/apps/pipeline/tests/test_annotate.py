import json
from itertools import chain, pairwise

import pytest
from django.core.exceptions import ValidationError

from apps.assessment.models import QuestionText
from apps.content.models import ChunkGloss, SentenceNote, SentenceTranslation, Story, StoryText, TokenGloss
from apps.curriculum.models import Course, Lexeme, LexemeGloss
from apps.curriculum.tests.factories import make_language, make_level, make_unit
from apps.pipeline import queue
from apps.pipeline.answers import Explanation, Questions
from apps.pipeline.errors import panel_text
from apps.pipeline.models import Job
from apps.pipeline.providers.base import LlmAnswerInvalid, LlmResult, LlmUsage
from apps.pipeline.providers.fake import FakeLlm, FakeParser
from apps.pipeline.samples import load_samples
from apps.pipeline.services import start_production, start_rewriting
from apps.pipeline.steps import annotate
from apps.pipeline.steps.annotate import AnnotationError, annotate_story
from apps.pipeline.steps.check import check_story
from apps.pipeline.steps.write import write_story
from apps.pipeline.worker import Worker

from .factories import make_calls

pytestmark = pytest.mark.django_db
SAMPLE = next(sample for sample in load_samples() if sample.story["title"] == "The Wrong Bus")


@pytest.fixture
def turkish():
    return make_language(code="tr", extra_letters="çğıöşü")


@pytest.fixture
def story(turkish):
    level = make_level(language=make_language(code="en"), max_sentence_words=10)
    Course.objects.create(code="c", title="C", learning_language=level.language, support_language=turkish)
    story = Story.objects.create(unit=make_unit(level=level), order=1, title="-", brief=SAMPLE.brief)
    write_story(story, make_calls(FakeLlm()), FakeParser())
    return story


class Explainer:
    """Gives the explanation of the sample for the sentences it is asked about, after the changes, one per call."""

    def __init__(self, *changes):
        self.changes = list(changes)
        self.requests = []

    def generate(self, *, user, schema, **_):
        self.requests.append(user)
        source = SAMPLE.annotation
        values = {name: source[name] for name in schema.model_fields}
        if schema is Explanation:
            numbers = [sentence["index"] for sentence in self.asked["sentences"]]
            values["sentences"] = [sentence for sentence in source["sentences"] if sentence["index"] in numbers]
        answer = schema.model_validate(values)
        change = self.changes.pop(0) if self.changes else None
        if isinstance(change, Exception):
            raise change
        if change:
            change(answer)
        return LlmResult(answer)

    @property
    def asked(self):
        return json.loads(self.requests[-1].partition("To annotate:\n")[2].partition("\n")[0])


def explain(story, language, provider=None):
    annotate_story(story, language, make_calls(provider or FakeLlm()))


def test_an_explained_story_has_meanings_translations_chunks_and_questions(story, turkish):
    explain(story, turkish)
    assert story.texts.get().title == "Yanlış Otobüs"
    for sentence in story.sentences.all():
        assert sentence.translations.count() == 1
        assert all(token.glosses.count() == 1 for token in sentence.tokens.all())
    chunk = story.sentences.get(index=5).chunks.get()
    assert (chunk.start_token, chunk.end_token, chunk.glosses.get().gloss) == (2, 3, "-e bakıyor")
    assert story.questions.count() == 3
    assert LexemeGloss.objects.get(lexeme__lemma="and", language=turkish).gloss == "ve"


def test_a_dictionary_word_keeps_its_meaning_and_is_not_asked_for_again(story, turkish):
    LexemeGloss.objects.create(lexeme=Lexeme.objects.get(lemma="and"), language=turkish, gloss="ile")
    model = Explainer()
    explain(story, turkish, model)
    assert LexemeGloss.objects.get(lexeme__lemma="and", language=turkish).gloss == "ile"
    request = json.loads(model.requests[0].partition("To annotate:\n")[2].partition("\n")[0])
    assert "bus|NOUN" in request["lexemes"]
    assert "and|CCONJ" not in request["lexemes"]


BAD_EXPLANATIONS = [
    (lambda a: a.sentences.pop(), "each must be there once"),
    (lambda a: a.sentences[2].tokens.pop(), "Sentence 2 has the words"),
    (lambda a: setattr(a.sentences[5].chunks[0], "end", 99), "chunk 2-99"),
    (lambda a: setattr(a.sentences[5].chunks[0], "end", 2), "chunk 2-2"),
    (lambda a: a.sentences[5].chunks.append(a.sentences[5].chunks[0]), "chunk 2-3"),
    (lambda a: a.lexemes.pop(), "no general meaning"),
]
BAD_QUESTIONS = [
    (lambda a: a.questions.pop(), "must be 3 questions and not 2"),
    (lambda a: a.questions[0].options.pop(), "Question 0 needs 3 different options"),
    (lambda a: a.questions[0].options.__setitem__(0, a.questions[0].options[1]), "different options"),
    (lambda a: a.questions[1].options_support.pop(), "Question 1: every option needs its translation"),
    (lambda a: setattr(a.questions[0], "answer", 3), "the answer is not one of the options"),
    (lambda a: setattr(a.questions[0], "evidence_sentence", 50), "there is no sentence 50"),
]
CASES = [(0, *case) for case in BAD_EXPLANATIONS] + [(1, *case) for case in BAD_QUESTIONS]


@pytest.mark.parametrize(("good_before", "change", "message"), CASES)
def test_an_answer_that_never_fits_is_refused_and_leaves_nothing(story, turkish, good_before, change, message):
    model = Explainer(*[None] * good_before, change, change)
    with pytest.raises(AnnotationError, match=message) as raised:
        explain(story, turkish, model)
    assert len(model.requests) == good_before + 2
    assert not raised.value.try_again
    assert not story.texts.exists()
    assert not story.questions.exists()
    assert not SentenceTranslation.objects.exists()


@pytest.mark.parametrize(("good_before", "change", "message"), CASES)
def test_the_second_try_hears_what_was_wrong(story, turkish, good_before, change, message):
    model = Explainer(*[None] * good_before, change)
    explain(story, turkish, model)
    assert "Your last answer could not be used" not in model.requests[good_before]
    assert message in model.requests[good_before + 1]
    assert story.questions.count() == 3


def test_an_answer_in_another_form_gets_a_second_try_too(story, turkish):
    model = Explainer(LlmAnswerInvalid("sentences.3.tokens.1.gloss: too long", LlmUsage()))
    explain(story, turkish, model)
    assert "- sentences.3.tokens.1.gloss: too long\n" in model.requests[1]
    assert story.texts.exists()


def test_a_long_story_is_explained_in_parts_of_whole_paragraphs(story, turkish, monkeypatch):
    monkeypatch.setattr(annotate, "PART_WORDS", 40)
    model = Explainer()
    explain(story, turkish, model)
    requests = [json.loads(r.partition("To annotate:\n")[2].partition("\n")[0]) for r in model.requests[:-1]]
    assert len(requests) > 1
    numbers = [[sentence["index"] for sentence in request["sentences"]] for request in requests]
    assert list(chain(*numbers)) == list(range(story.sentence_count))
    paragraphs = dict(story.sentences.values_list("index", "paragraph_index"))
    assert all(paragraphs[a[-1]] < paragraphs[b[0]] for a, b in pairwise(numbers))
    # Every part sees the whole story, and no dictionary word is asked for twice.
    assert all("[0] Deniz is new in the city." in request for request in model.requests)
    asked = list(chain(*(request["lexemes"] for request in requests)))
    assert len(asked) == len(set(asked)) == LexemeGloss.objects.count()
    assert all(token.glosses.count() == 1 for s in story.sentences.all() for token in s.tokens.all())


def test_explaining_again_takes_the_place_of_the_first_time(story, turkish):
    explain(story, turkish)
    explain(story, turkish)
    assert story.texts.count() == 1
    assert story.questions.count() == 3
    assert story.sentences.get(index=5).chunks.count() == 1


def test_what_a_person_corrected_stays(story, turkish):
    explain(story, turkish)
    look = story.sentences.get(index=5)
    SentenceNote.objects.filter(sentence__story=story).delete()
    SentenceNote.objects.create(sentence=look, language=turkish, text="Not", is_edited=True)
    corrected = {
        StoryText: ({"story": story}, "title"),
        SentenceTranslation: ({"sentence": look}, "text"),
        TokenGloss: ({"token": look.tokens.get(index=1)}, "gloss"),
        ChunkGloss: ({"chunk__sentence": look}, "gloss"),
        QuestionText: ({"question__index": 1}, "prompt"),
    }
    for model, (which, field) in corrected.items():
        assert model.objects.filter(**which).update(**{field: "Benim", "is_edited": True}) == 1
    explain(story, turkish)
    for model, (which, field) in corrected.items():
        assert getattr(model.objects.get(**which), field) == "Benim", model
    assert look.notes.get().text == "Not"
    # The rest was explained anew.
    assert look.tokens.get(index=2).glosses.get().is_edited is False
    assert SentenceTranslation.objects.filter(sentence__story=story).count() == story.sentence_count
    assert story.questions.count() == 3


def test_a_text_that_is_written_anew_does_not_keep_the_corrections_of_the_old_one(story, turkish):
    # The panel says so before it starts: the text, the explanations and the corrections go.
    explain(story, turkish)
    assert StoryText.objects.filter(story=story).update(title="Benim", is_edited=True) == 1
    assert QuestionText.objects.filter(question__index=1).update(prompt="Benim", is_edited=True) == 1
    write_story(story, make_calls(FakeLlm()), FakeParser())
    assert not story.texts.exists()
    assert not story.questions.exists()
    explain(story, turkish)
    assert story.texts.get().title == "Yanlış Otobüs"
    assert story.questions.count() == 3
    assert not QuestionText.objects.filter(prompt="Benim").exists()
    assert not QuestionText.objects.filter(is_edited=True).exists()


def test_the_step_has_the_same_input_before_and_after_it_ran(story, turkish):
    # Otherwise a job that is tried again because of a later step pays for the explanation twice.
    job = Job(kind=Job.Kind.PRODUCE_STORY, story=story)
    before = annotate.STEP.inputs(job)
    explain(story, turkish)
    assert annotate.STEP.inputs(job) == before


def test_a_second_language_to_explain_in_is_an_error_and_erases_nothing(story, turkish):
    other = make_language()
    Course.objects.create(code="d", title="D", learning_language=story.language, support_language=other)
    with pytest.raises(AnnotationError, match="one language to explain in, and not 2"):
        annotate.STEP.inputs(Job(kind=Job.Kind.ANNOTATE_STORY, story=story))


def test_a_second_course_stops_the_production_before_anything_is_written_and_says_why(story, turkish):
    Course.objects.create(code="d", title="D", learning_language=story.language, support_language=make_language())
    for start in (lambda: start_production(story), lambda: start_rewriting(story.sentences.first(), "Deniz is new.")):
        with pytest.raises(ValidationError, match="2 destek dili var"):
            start()
    assert not Job.objects.filter(story=story).exists()


def test_a_job_that_finds_a_second_course_says_so_in_the_panel(story, turkish):
    job = queue.enqueue(Job.Kind.ANNOTATE_STORY, story)
    Course.objects.create(code="d", title="D", learning_language=story.language, support_language=make_language())
    assert Worker().work_once()
    job.refresh_from_db()
    assert (job.status, job.attempts) == (Job.Status.FAILED, 1)
    assert "2 destek dili var" in job.error
    assert not story.questions.exists()


def test_a_language_without_a_course_says_so_in_the_panel(story, turkish):
    Course.objects.all().delete()
    with pytest.raises(AnnotationError, match="one language to explain in, and not 0") as refused:
        annotate.STEP.inputs(Job(kind=Job.Kind.ANNOTATE_STORY, story=story))
    assert panel_text(refused.value) == "Bu dilin kursu yok."


def test_the_report_looks_at_questions_and_translations_too(story, turkish):
    explain(story, turkish)
    issues = {issue["code"]: issue["message"] for issue in check_story(story, FakeParser()).issues}
    assert "holiday (?)" in issues["question_words"]
    assert "ticket" not in issues["question_words"]  # the story has it
    assert "support_letters" not in issues
    SentenceTranslation.objects.update(text="Bugun isteki ilk gunu.")
    issues = {issue["code"]: issue["message"] for issue in check_story(story, FakeParser()).issues}
    assert issues["support_letters"].endswith("ç, ğ, ı, ö, ş, ü harflerinden hiçbiri yok.")


def test_the_two_answers_make_up_the_explanation_of_a_sample():
    assert Questions.model_fields.keys() | Explanation.model_fields.keys() == SAMPLE.annotation.keys()
