import pytest
from django.core.exceptions import ValidationError

from apps.audio.tests.factories import make_voice
from apps.content.models import Token, TokenGloss
from apps.content.tests.factories import make_story
from apps.curriculum.models import Course
from apps.pipeline.models import Job, ValidationReport
from apps.pipeline.providers.fake import FakeTts
from apps.pipeline.samples import load_samples
from apps.pipeline.services import accept_error, approval_problems, approve_story
from apps.pipeline.steps.assemble import assemble_story
from apps.pipeline.steps.check import text_hash
from apps.pipeline.steps.speak import speak_story

from .factories import make_finished_story

pytestmark = pytest.mark.django_db
ERROR = {"code": "level", "severity": "error", "message": "Too hard.", "sentence_index": None, "sentence": ""}


@pytest.fixture
def story():
    """As the worker leaves it, without an error."""
    story = make_finished_story(load_samples()[0])
    add_report(story)
    return story


def add_report(story, *issues):
    issues = [ERROR | {"accepted": None} | issue for issue in issues]
    return ValidationReport.objects.create(story=story, passed=not issues, issues=issues, input_hash=text_hash(story))


def refuses(story, reason):
    status = story.status
    with pytest.raises(ValidationError, match=reason):
        approve_story(story)
    story.refresh_from_db()
    assert story.status == status


def test_a_complete_story_can_be_approved(story):
    assert approval_problems(story) == []
    approve_story(story)
    story.refresh_from_db()
    assert story.status == "approved"


def test_a_story_that_was_never_checked_cannot(story):
    story.validation_reports.all().delete()
    refuses(story, "henüz denetlenmedi")


def test_the_newest_report_counts(story):
    add_report(story, {})
    refuses(story, "açık hata")
    add_report(story)
    approve_story(story)


def test_a_report_from_before_a_correction_does_not_count(story):
    Token.objects.filter(sentence=story.sentences.first(), index=0).update(lemma="late", pos="NOUN")
    refuses(story, "son denetimden sonra değişti")
    add_report(story)
    approve_story(story)


def test_an_error_passes_once_a_person_has_accepted_it(story):
    report = add_report(story, {}, {"message": "Too long."})
    accept_error(report, 0, ValidationReport.Acceptance.FALSE_ALARM)
    refuses(story, "açık hata")
    accept_error(report, 1, ValidationReport.Acceptance.TOLERATED)
    assert approval_problems(story) == []
    accept_error(report, 0, None)
    refuses(story, "açık hata")


@pytest.mark.django_db(transaction=True)
def test_an_error_is_accepted_by_a_request_that_opened_no_transaction(story):
    # Every other test runs inside one, which hides a lock that is taken without it.
    report = add_report(story, {})
    accept_error(report, 0, ValidationReport.Acceptance.TOLERATED)
    assert approval_problems(story) == []


def test_only_an_error_of_the_newest_report_can_be_accepted(story):
    old, new = add_report(story, {}), add_report(story, {})
    with pytest.raises(ValidationError, match="yeni bir denetim"):
        accept_error(old, 0, ValidationReport.Acceptance.TOLERATED)
    with pytest.raises(ValidationError, match="böyle bir sorun yok"):
        accept_error(new, 1, ValidationReport.Acceptance.TOLERATED)


def test_every_active_voice_must_have_spoken_the_story(story):
    second = make_voice(language=story.language)
    count = story.sentences.count()
    refuses(story, f"{count} cümlenin {second} sesi eksik")
    speak_story(story, second, FakeTts())
    refuses(story, f"Hikâyenin {second} sesi eksik")
    assemble_story(story, second)
    approve_story(story)


def test_a_sound_from_before_a_correction_does_not_count(story):
    """The word is said otherwise now, but the number of sentences and words is the same."""
    voice = story.narrations.get().voice
    Token.objects.filter(sentence=story.sentences.first(), index=0).update(spoken_as="lasst")
    refuses(story, f"1 cümlenin {voice} sesi eksik ya da eski")
    speak_story(story, voice, FakeTts())
    refuses(story, f"Hikâyenin {voice} sesi eksik ya da eski")
    assemble_story(story, voice)
    approve_story(story)


def test_a_language_without_a_voice_has_no_finished_story(story):
    voice = story.narrations.get().voice
    type(voice).objects.update(is_active=False, is_default=False)
    refuses(story, "etkin bir sesi yok")


def test_a_story_that_could_not_be_published_cannot(story):
    TokenGloss.objects.filter(token__sentence=story.sentences.first(), token__index=0).delete()
    refuses(story, "eksik: 1 kelime anlamı")


def test_a_story_that_belongs_to_no_course_cannot(story):
    Course.objects.all().delete()
    refuses(story, "kursu yok")


def test_a_story_waits_for_its_job(story):
    Job.objects.create(kind=Job.Kind.SYNTHESIZE_STORY, story=story)
    refuses(story, "Bitmemiş bir iş var: seslendirme")


def test_a_story_without_a_text_cannot():
    refuses(make_story(status="in_review"), "metni yok")


def test_a_complete_draft_still_goes_through_review(story):
    type(story).objects.filter(pk=story.pk).update(status="draft")
    story.refresh_from_db()
    refuses(story, "durumu değiştirilemez")
