import pytest

from apps.content.models import Story
from apps.content.services import replace_sentence
from apps.content.tests.factories import make_draft
from apps.curriculum.models import BannedTerm, Lexeme
from apps.pipeline.models import ValidationReport
from apps.pipeline.providers.fake import FakeParser
from apps.pipeline.samples import load_samples
from apps.pipeline.services import accept_error
from apps.pipeline.steps.check import check_story

from .factories import make_written_story

pytestmark = pytest.mark.django_db
SAMPLE = next(sample for sample in load_samples() if sample.story["title"] == "The Wrong Bus")


@pytest.fixture
def written():
    return make_written_story(SAMPLE)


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


def test_what_was_accepted_stays_accepted_until_the_sentence_changes(written):
    BannedTerm.objects.create(language=written.language, term="bus")
    report = check_story(written, FakeParser())
    banned = [number for number, issue in enumerate(report.issues) if issue["code"] == "banned_terms"]
    assert banned
    accept_error(report, banned[0], ValidationReport.Acceptance.FALSE_ALARM)
    again = check_story(written, FakeParser())
    assert [issue["accepted"] for issue in again.issues] == [issue["accepted"] for issue in report.issues]
    assert again.issues[banned[0]]["accepted"] == "false_alarm"

    sentence = written.sentences.get(index=again.issues[banned[0]]["sentence_index"])
    draft = make_draft(sentence.text.replace("bus", "old bus"))
    replace_sentence(sentence, draft.text, draft.tokens)
    changed = [issue for issue in check_story(written, FakeParser()).issues if issue["code"] == "banned_terms"]
    assert changed
    assert {issue["accepted"] for issue in changed if issue["sentence_index"] == sentence.index} == {None}
