"""Which steps each kind of job has, in order."""

from .models import Job
from .steps import annotate, check, review, speak, write
from .steps.base import Step

STEPS: dict[Job.Kind, tuple[Step, ...]] = {
    Job.Kind.PRODUCE_STORY: (write.STEP, check.STEP, annotate.STEP, speak.STEP, review.STEP),
}
