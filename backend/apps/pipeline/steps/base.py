"""What a step is, and what it may do besides its own work."""

from collections.abc import Callable
from dataclasses import dataclass

from apps.pipeline import queue
from apps.pipeline.models import Job, StepRun


class WorkerStops(Exception):
    """The worker was told to end. The step stops where it is; the next worker does it again."""


@dataclass
class Context:
    job: Job
    run: StepRun
    stopping: Callable[[], bool] = lambda: False
    """Whether the worker was told to end."""

    def log(self, line: str) -> None:
        """For the person who looks at the job in the panel."""
        self.run.log += f"{line}\n"
        self.run.save(update_fields=("log", "updated_at"))

    def beat(self) -> None:
        """To be called between the parts of long work. Ends the step when the job was cancelled or the worker ends."""
        queue.beat(self.job)
        if self.stopping():
            raise WorkerStops


@dataclass(frozen=True)
class Step:
    name: str
    run: Callable[[Context], None]
    """Can be run again at any time: it replaces what it wrote before."""
    inputs: Callable[[Job], object]
    """Everything the result depends on, as JSON values: texts, settings, versions of prompts."""
