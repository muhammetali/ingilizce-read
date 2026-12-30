"""What the panel and the worker may ask of the production line."""

from django.contrib.auth.base_user import AbstractBaseUser
from django.core.exceptions import ValidationError
from django.db import transaction

from apps.audio.selectors import required_voices, silent_sentence_count
from apps.content.models import Story
from apps.content.services import change_status, check_open

from . import queue
from .models import Job


@transaction.atomic
def start_production(story: Story, user: AbstractBaseUser | None = None) -> Job:
    """Have the worker write, explain and speak the story. A text that is there already will be replaced."""
    check_open(story)
    if not story.brief.strip():
        raise ValidationError(f"“{story}” hikâyesinin konu notu boş; model ne yazacağını bilemez.")
    return queue.enqueue(Job.Kind.PRODUCE_STORY, story, created_by=user)


def approval_problems(story: Story) -> list[str]:
    """Why the story cannot be approved yet, in words for the panel. Empty when it can."""
    problems = []
    report = story.validation_reports.first()
    if report is None:
        problems.append("Hikâye henüz denetlenmedi.")
    elif not report.passed:
        problems.append("Denetim raporunda açık hata var.")
    if not story.sentences.exists():
        problems.append("Hikâyenin metni yok.")
    voices = required_voices(story)
    if not voices:
        problems.append("Bu dilin etkin bir sesi yok.")
    for voice in voices:
        if missing := silent_sentence_count(story, voice):
            problems.append(f"{missing} cümlenin {voice} sesi eksik.")
    return problems


@transaction.atomic
def approve_story(story: Story) -> None:
    """Mark a story as ready to publish. The only way to approve one."""
    if problems := approval_problems(story):
        raise ValidationError(problems)
    change_status(story, Story.Status.APPROVED)
