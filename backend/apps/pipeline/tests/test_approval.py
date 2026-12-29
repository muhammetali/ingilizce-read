import pytest
from django.core.exceptions import ValidationError

from apps.audio.tests.factories import make_sentence_audio, make_voice
from apps.content.tests.factories import make_story
from apps.pipeline.models import ValidationReport
from apps.pipeline.services import approval_problems, approve_story

pytestmark = pytest.mark.django_db


@pytest.fixture
def story():
    """In review, checked, and spoken by the only voice of its language."""
    story = make_story("The bus stops.", "Deniz gets on.", status="in_review")
    voice = make_voice(language=story.language)
    for sentence in story.sentences.all():
        make_sentence_audio(sentence, voice)
    ValidationReport.objects.create(story=story, passed=True)
    return story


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
    ValidationReport.objects.create(story=story, passed=False)
    refuses(story, "açık hata")
    ValidationReport.objects.create(story=story, passed=True)
    approve_story(story)


def test_every_active_voice_must_have_spoken_every_sentence(story):
    second = make_voice(language=story.language)
    refuses(story, f"2 cümlenin {second} sesi eksik")
    make_sentence_audio(story.sentences.first(), second)
    refuses(story, f"1 cümlenin {second} sesi eksik")


def test_a_language_without_a_voice_has_no_finished_story(story):
    story.sentences.first().audios.get().voice.__class__.objects.update(is_active=False)
    refuses(story, "etkin bir sesi yok")


def test_a_story_without_a_text_cannot():
    story = make_story(status="in_review")
    make_voice(language=story.language)
    ValidationReport.objects.create(story=story, passed=True)
    refuses(story, "metni yok")


def test_a_complete_draft_still_goes_through_review(story):
    type(story).objects.filter(pk=story.pk).update(status="draft")
    story.refresh_from_db()
    refuses(story, "durumu değiştirilemez")
