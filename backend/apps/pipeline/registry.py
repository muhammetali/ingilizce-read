"""Which steps each kind of job has, in order."""

from .models import Job
from .steps import annotate, assemble, check, review, sample_voice, speak, write
from .steps.base import Step

STEPS: dict[Job.Kind, tuple[Step, ...]] = {
    Job.Kind.PRODUCE_STORY: (write.STEP, annotate.STEP, check.STEP, speak.STEP, assemble.STEP, review.STEP),
    Job.Kind.ANNOTATE_STORY: (annotate.STEP, check.STEP),
    Job.Kind.SYNTHESIZE_STORY: (speak.STEP, assemble.STEP),
    Job.Kind.SAMPLE_VOICE: (sample_voice.STEP,),
}
