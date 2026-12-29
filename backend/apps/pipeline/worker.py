"""Works off the queue: takes a job, runs its steps, and says how it went."""

import hashlib
import json
import logging
import socket
import threading
import uuid
from collections.abc import Callable

from django.db import InterfaceError, OperationalError, close_old_connections, transaction
from django.utils import timezone

from apps.content.models import Story

from . import queue
from .errors import panel_text, worth_another_try
from .models import Job, StepRun
from .registry import STEPS
from .steps.base import Context, Step

logger = logging.getLogger(__name__)
IDLE_SECONDS = 2


class Worker:
    def __init__(self) -> None:
        # Not the process number: after a restart of the container the next process would have the same one.
        self.name = f"{socket.gethostname()}-{uuid.uuid4().hex[:8]}"
        self._stop = threading.Event()

    def stop(self, *_: object) -> None:
        """Finish the step at hand and begin no other."""
        logger.info("stopping after this step")
        self._stop.set()

    def run(self) -> None:
        logger.info("worker %s is waiting for jobs", self.name)
        while not self._stop.is_set():
            close_old_connections()
            try:
                worked = self.work_once()
            except OperationalError, InterfaceError:
                logger.exception("the database does not answer")
                worked = False
            if not worked:
                self._stop.wait(IDLE_SECONDS)

    def work_once(self) -> bool:
        """Do the next job, if there is one."""
        queue.requeue_abandoned()
        job = queue.claim(self.name)
        if job:
            run_job(job, self._stop.is_set)
        return job is not None


def run_now(kind: Job.Kind, story: Story) -> Job:
    """Do a job here instead of leaving it to the worker. Raises when it does not succeed."""
    with transaction.atomic():
        # Claimed before anyone else can see it.
        job = queue.claim("here", only=queue.enqueue(kind, story, max_attempts=1))
    run_job(job)
    if job.status != Job.Status.SUCCEEDED:
        raise RuntimeError(f"{job}: {job.error}")
    return job


def run_job(job: Job, stopping: Callable[[], bool] = lambda: False) -> None:
    """Run the steps of a claimed job. Steps that an earlier attempt finished with the same input are not run again."""
    logger.info("job %s: %s, attempt %s", job.pk, job.kind, job.attempts)
    steps = STEPS[Job.Kind(job.kind)]
    finished = dict(job.steps.filter(status=StepRun.Status.SUCCEEDED).order_by("id").values_list("step", "input_hash"))
    try:
        for step in steps:
            if stopping():
                queue.hand_back(job)
                return
            queue.beat(job)
            if not _run_step(job, step, finished):
                return
        queue.succeed(job)
    except queue.JobLost:
        logger.info("job %s was cancelled or taken over", job.pk)


def _run_step(job: Job, step: Step, finished: dict[str, str]) -> bool:
    """Whether the job can go on. `finished` holds the input of the steps that are done."""
    run = StepRun.objects.create(job=job, step=step.name)
    try:
        run.input_hash = _hash(step.inputs(job))
        if finished.get(step.name) == run.input_hash:
            run.was_cached = True
        else:
            # What follows was made from the old result, even if the new one looks the same.
            finished.clear()
            step.run(Context(job, run))
    except queue.JobLost:
        _end(run, StepRun.Status.FAILED, "Durduruldu.")
        raise
    except Exception as error:
        logger.exception("job %s: step %s failed", job.pk, step.name)
        _end(run, StepRun.Status.FAILED, f"{type(error).__name__}: {error}")
        queue.fail(job, panel_text(error), try_again=worth_another_try(error))
        return False
    _end(run, StepRun.Status.SUCCEEDED)
    return True


def _end(run: StepRun, status: StepRun.Status, line: str = "") -> None:
    run.status, run.finished_at = status, timezone.now()
    if line:
        run.log += f"{line}\n"
    run.save()


def _hash(inputs: object) -> str:
    return hashlib.sha256(json.dumps(inputs, sort_keys=True, ensure_ascii=False).encode()).hexdigest()
