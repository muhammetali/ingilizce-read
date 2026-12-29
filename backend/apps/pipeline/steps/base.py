"""What a step is, and what it may do besides its own work."""

from collections.abc import Callable
from dataclasses import dataclass

from apps.pipeline import queue
from apps.pipeline.models import Job, StepRun


@dataclass
class Context:
    job: Job
    run: StepRun

    def log(self, line: str) -> None:
        """For the person who looks at the job in the panel."""
        self.run.log += f"{line}\n"
        self.run.save(update_fields=("log", "updated_at"))

    def beat(self) -> None:
        """To be called between the parts of long work. Ends the step when the job was cancelled."""
        queue.beat(self.job)


@dataclass(frozen=True)
class Step:
    name: str
    run: Callable[[Context], None]
    """Can be run again at any time: it replaces what it wrote before."""
    inputs: Callable[[Job], object]
    """Everything the result depends on, as JSON values: texts, settings, versions of prompts."""
