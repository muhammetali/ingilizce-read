"""The approved stories of a course reach the readers. The work itself is in `publishing`."""

from apps.pipeline.models import Job
from apps.publishing.services import publish_course

from .base import Context, Step


def _run(context: Context) -> None:
    job = context.job
    result = publish_course(job.course, user=job.created_by, notes=job.payload["notes"])
    context.log(f"Yayınlandı: {result.release}, {len(result.release.manifest['stories'])} hikâye")
    for story, reason in result.skipped.items():
        context.log(f"Atlandı: {story}. {reason}")


def _inputs(job: Job) -> object:
    return [job.course_id, job.payload]


STEP = Step("publish", _run, _inputs)
