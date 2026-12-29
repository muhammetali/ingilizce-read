"""The end of the production: from here on the story belongs to the person who reviews it."""

from apps.content.models import Story
from apps.content.services import change_status
from apps.pipeline.models import Job

from .base import Context, Step


def _run(context: Context) -> None:
    story = context.job.story
    if story.status == Story.Status.DRAFT:
        change_status(story, Story.Status.IN_REVIEW)


def _inputs(job: Job) -> object:
    return job.story.status


STEP = Step("review", _run, _inputs)
