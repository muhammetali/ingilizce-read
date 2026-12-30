"""What the steps need around them."""

from apps.pipeline.model_calls import ModelCalls
from apps.pipeline.models import Job
from apps.pipeline.providers.base import LlmProvider


def make_calls(provider: LlmProvider, beat=lambda: None) -> ModelCalls:
    """The provider as a step sees it, for a job that is not in the queue."""
    job = Job.objects.create(kind=Job.Kind.PRODUCE_STORY, status=Job.Status.SUCCEEDED)
    return ModelCalls(provider, job, beat)
