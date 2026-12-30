"""Which steps each kind of job has, in order."""

from .models import Job
from .steps import annotate, check, review, speak, write
from .steps.base import Step

STEPS: dict[Job.Kind, tuple[Step, ...]] = {
    Job.Kind.PRODUCE_STORY: (write.STEP, annotate.STEP, check.STEP, speak.STEP, review.STEP),
    Job.Kind.ANNOTATE_STORY: (annotate.STEP, check.STEP),
}
