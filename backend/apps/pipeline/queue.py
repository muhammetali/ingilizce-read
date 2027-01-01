"""The queue of the worker: one row per job, no other service. Only this module changes the status of a job."""

import logging
from datetime import timedelta

from django.core.exceptions import ValidationError
from django.db import transaction
from django.utils import timezone

from apps.content.models import Story
from apps.curriculum.models import Course

from .models import Job, StepRun

logger = logging.getLogger(__name__)
Status = Job.Status

FIRST_WAIT = timedelta(seconds=30)
"""Before the second attempt; four times as long before each further one."""
SILENCE_LIMIT = timedelta(minutes=15)
"""A worker that has not been heard of for so long is gone."""


FREE = {"locked_by": "", "locked_at": None}


class JobLost(Exception):
    """The job was cancelled, or another worker has it: whoever worked on it must stop."""


@transaction.atomic
def enqueue(kind: Job.Kind, story: Story | None = None, course: Course | None = None, **values: object) -> Job:
    """`values` are other fields of the job, such as `payload` and `created_by`."""
    job = Job(kind=kind, story=story, course=course, **values)
    if job.subject:
        _lock(job.subject)
        check_free(job.subject)
    job.save()
    return job


@transaction.atomic
def claim(worker: str, only: Job | None = None) -> Job | None:
    """The job that has waited longest, from now on in the hands of this worker."""
    now = timezone.now()
    waiting = Job.objects.filter(status=Status.QUEUED, run_after__lte=now)
    if only:
        waiting = waiting.filter(pk=only.pk)
    job = waiting.select_for_update(skip_locked=True).order_by("run_after", "id").first()
    if job is None:
        return None
    job.status, job.attempts = Status.RUNNING, job.attempts + 1
    job.locked_by, job.locked_at = worker, now
    job.started_at, job.finished_at, job.error = job.started_at or now, None, ""
    job.save()
    return job


def beat(job: Job) -> None:
    """Say that the worker is alive. Raises when the job is not its own any more."""
    _update_own(job, locked_at=timezone.now())


def succeed(job: Job) -> None:
    _update_own(job, status=Status.SUCCEEDED, finished_at=timezone.now(), **FREE)


def fail(job: Job, error: str, *, try_again: bool) -> None:
    """Put the job back for a later attempt, or end it when there is no use or no attempt left."""
    now = timezone.now()
    if try_again and job.attempts < job.max_attempts:
        wait = FIRST_WAIT * 4 ** (job.attempts - 1)
        _update_own(job, status=Status.QUEUED, run_after=now + wait, error=error, **FREE)
    else:
        _update_own(job, status=Status.FAILED, finished_at=now, error=error, **FREE)


def hand_back(job: Job) -> None:
    """The worker stops before the job is done; this was not an attempt."""
    _update_own(job, status=Status.QUEUED, attempts=job.attempts - 1, run_after=timezone.now(), **FREE)


@transaction.atomic
def requeue_abandoned() -> int:
    """Take back the jobs of workers that are gone. A job that keeps ending its worker is given up in the end."""
    now = timezone.now()
    jobs = Job.objects.select_for_update(skip_locked=True).filter(
        status=Status.RUNNING, locked_at__lt=now - SILENCE_LIMIT
    )
    for job in jobs:
        logger.warning("job %s: worker %s is gone", job.pk, job.locked_by)
        job.steps.filter(status=StepRun.Status.RUNNING).update(status=StepRun.Status.FAILED, finished_at=now)
        fail(job, "İşçi işi yarıda bıraktı.", try_again=True)
    # Cancelled under the hands of a worker that is gone since: nobody else lets go of these.
    Job.objects.filter(status=Status.CANCELLED, locked_at__lt=now - SILENCE_LIMIT).update(updated_at=now, **FREE)
    return len(jobs)


@transaction.atomic
def cancel(job: Job) -> None:
    """A waiting job never starts; a running one stops at the next sign of life of its worker.

    Until then the step at hand may write, so the job stays in the hands of that worker and keeps its story: `let_go`.
    """
    job = Job.objects.select_for_update().get(pk=job.pk)
    if job.status not in Job.ACTIVE:
        raise ValidationError(f"{job}: yalnızca sıradaki ya da çalışan iş iptal edilir.")
    job.status, job.finished_at = Status.CANCELLED, timezone.now()
    job.save()


@transaction.atomic
def retry(job: Job) -> None:
    """Start a job that has ended badly once more. The steps that it had finished are not done again."""
    if job.subject:
        _lock(job.subject)
    job = Job.objects.select_for_update(of=("self",)).select_related("story", "course").get(pk=job.pk)
    if job.status not in {Status.FAILED, Status.CANCELLED}:
        raise ValidationError(f"{job}: yalnızca hata vermiş ya da iptal edilmiş iş yeniden denenir.")
    if job.subject:
        check_free(job.subject)
    job.status, job.attempts, job.run_after = Status.QUEUED, 0, timezone.now()
    job.finished_at, job.locked_by, job.locked_at = None, "", None
    job.save()


def let_go(job: Job) -> None:
    """The worker has stopped working on a job that was cancelled under its hands. Its story is free from now on."""
    held = Job.objects.filter(pk=job.pk, status=Status.CANCELLED, locked_by=job.locked_by)
    held.update(updated_at=timezone.now(), **FREE)


def _update_own(job: Job, **values: object) -> None:
    """Change the job only if this worker still has it."""
    mine = Job.objects.filter(pk=job.pk, status=Status.RUNNING, locked_by=job.locked_by)
    if not mine.update(updated_at=timezone.now(), **values):
        raise JobLost(f"job {job.pk}")
    for name, value in values.items():
        setattr(job, name, value)


def check_free(subject: Story | Course) -> None:
    """Raises while a job works on it, waits to, or was cancelled and is not out of the hands of its worker yet."""
    if holding := subject.jobs.filter(Job.HOLDING).first():
        raise ValidationError(f"“{subject}” için bitmemiş bir iş var: {holding}.")


def _lock(subject: Story | Course) -> None:
    """Two people who press a button together: the second one waits here and then finds the job of the first."""
    type(subject).objects.select_for_update().get(pk=subject.pk)
