"""What the steps need around them."""

from apps.content.models import Story
from apps.curriculum.tests.factories import make_language, make_level, make_unit
from apps.pipeline.model_calls import ModelCalls
from apps.pipeline.models import Job
from apps.pipeline.providers.base import LlmProvider
from apps.pipeline.providers.fake import FakeLlm, FakeParser
from apps.pipeline.samples import Sample
from apps.pipeline.steps.write import write_story


def make_calls(provider: LlmProvider, beat=lambda: None) -> ModelCalls:
    """The provider as a step sees it, for a job that is not in the queue."""
    job = Job.objects.create(kind=Job.Kind.PRODUCE_STORY, status=Job.Status.SUCCEEDED)
    return ModelCalls(provider, job, beat)


def make_written_story(sample: Sample) -> Story:
    """The story of a sample, cut into sentences and words."""
    level = make_level(language=make_language(code="en"), max_sentence_words=10)
    story = Story.objects.create(unit=make_unit(level=level), order=1, title="-", brief=sample.brief)
    write_story(story, make_calls(FakeLlm()), FakeParser())
    return story
