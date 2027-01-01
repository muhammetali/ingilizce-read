"""Works off the queue: takes a job, runs its steps, and says how it went."""

import hashlib
import json
import logging
import os
import socket
import threading
import uuid
from collections.abc import Callable
from datetime import datetime

from django.db import InterfaceError, OperationalError, close_old_connections, transaction
from django.utils import timezone

from apps.content.models import Story

from . import queue
from .errors import panel_text, worth_another_try
from .models import Job, StepRun
from .registry import STEPS
from .steps.base import Context, Step, WorkerStops

logger = logging.getLogger(__name__)
IDLE_SECONDS = 2
WATCH_SECONDS = 30
STUCK = os.EX_TEMPFAIL
"""What the process of a worker ends with when it ends itself."""


class Worker:
    def __init__(self, give_up: Callable[[int], object] = os._exit) -> None:
        # Not the process number: after a restart of the container the next process would have the same one.
        self.name = f"{socket.gethostname()}-{uuid.uuid4().hex[:8]}"
        self._stop = threading.Event()
        self._job: Job | None = None
        self._give_up = give_up
        self._watch: threading.Thread | None = None

    def stop(self, *_: object) -> None:
        """Begin no other step. The one at hand ends at its next sign of life and is done again by the next worker."""
        logger.info("stopping")
        self._stop.set()

    def run(self) -> None:
        logger.info("worker %s is waiting for jobs", self.name)
        done = threading.Event()
        self._watch = threading.Thread(target=self._look, args=(done,), name="watch", daemon=True)
        self._watch.start()
        try:
            while not self._stop.is_set():
                close_old_connections()
                try:
                    worked = self.work_once()
                except OperationalError, InterfaceError:
                    logger.exception("the database does not answer")
                    worked = False
                if not worked:
                    self._stop.wait(IDLE_SECONDS)
        finally:
            done.set()
            self._watch.join()

    def work_once(self) -> bool:
        """Do the next job, if there is one."""
        queue.requeue_abandoned()
        job = queue.claim(self.name)
        if job:
            self._job = job
            try:
                run_job(job, self._stop.is_set)
            finally:
                self._job = None
        return job is not None

    def is_silent(self, now: datetime) -> bool:
        """Whether the job at hand has given no sign of life for so long that the queue takes this worker for gone."""
        job = self._job
        heard = job.locked_at if job else None
        return heard is not None and now - heard > queue.SILENCE_LIMIT

    def is_watching(self) -> bool:
        return self._watch is not None and self._watch.is_alive()

    def _look(self, done: threading.Event) -> None:
        """Beside the work, so that a step that hangs cannot keep it from looking.

        A worker that the queue takes for gone has to be gone: another one gets its job, and two must not write on
        the same story. Nobody else would notice either. The container starts again, and the next worker finds the job.
        """
        while not done.wait(WATCH_SECONDS):
            if self.is_silent(timezone.now()):
                logger.critical("worker %s is stuck: no sign of life for %s", self.name, queue.SILENCE_LIMIT)
                self._give_up(STUCK)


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
        try:
            for step in steps:
                if stopping():
                    raise WorkerStops
                queue.beat(job)
                if not _run_step(job, step, finished, stopping):
                    return
            queue.succeed(job)
        except WorkerStops:
            logger.info("job %s goes back to the queue", job.pk)
            queue.hand_back(job)
    except queue.JobLost:
        logger.info("job %s was cancelled or taken over", job.pk)
        queue.let_go(job)


def _run_step(job: Job, step: Step, finished: dict[str, str], stopping: Callable[[], bool]) -> bool:
    """Whether the job can go on. `finished` holds the input of the steps that are done."""
    run = StepRun.objects.create(job=job, step=step.name)
    try:
        run.input_hash = _hash(step.inputs(job))
        if finished.get(step.name) == run.input_hash:
            run.was_cached = True
        else:
            # What follows was made from the old result, even if the new one looks the same.
            finished.clear()
            step.run(Context(job, run, stopping))
    except queue.JobLost, WorkerStops:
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
