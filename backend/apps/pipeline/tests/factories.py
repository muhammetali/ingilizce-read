"""What the steps need around them."""

from apps.audio.tests.factories import make_voice
from apps.content.models import Story
from apps.content.services import change_status
from apps.curriculum.models import Course
from apps.curriculum.tests.factories import make_language, make_level, make_unit
from apps.pipeline.model_calls import ModelCalls
from apps.pipeline.models import Job
from apps.pipeline.providers.base import LlmProvider
from apps.pipeline.providers.fake import FakeLlm, FakeParser, FakeTts
from apps.pipeline.samples import Sample
from apps.pipeline.steps.annotate import annotate_story
from apps.pipeline.steps.assemble import assemble_story
from apps.pipeline.steps.check import check_story
from apps.pipeline.steps.speak import speak_story
from apps.pipeline.steps.write import write_story


def make_calls(provider: LlmProvider, beat=lambda: None) -> ModelCalls:
    """The provider as a step sees it, for a job that is not in the queue."""
    job = Job.objects.create(kind=Job.Kind.PRODUCE_STORY, status=Job.Status.SUCCEEDED)
    return ModelCalls(provider, job, beat)


def make_finished_story(sample: Sample) -> Story:
    """The story of a sample as the worker leaves it: explained, checked, spoken by one voice and in review."""
    story = make_written_story(sample)
    support = make_language(code="tr", extra_letters="çğıöşü")
    Course.objects.create(code="en-tr", title="C", learning_language=story.language, support_language=support)
    annotate_story(story, support, make_calls(FakeLlm()))
    check_story(story, FakeParser())
    voice = make_voice(language=story.language, is_default=True)
    speak_story(story, voice, FakeTts())
    assemble_story(story, voice)
    change_status(story, Story.Status.IN_REVIEW)
    return story


def make_written_story(sample: Sample) -> Story:
    """The story of a sample, cut into sentences and words."""
    level = make_level(language=make_language(code="en"), max_sentence_words=10)
    story = Story.objects.create(unit=make_unit(level=level), order=1, title="-", brief=sample.brief)
    write_story(story, make_calls(FakeLlm()), FakeParser())
    return story
