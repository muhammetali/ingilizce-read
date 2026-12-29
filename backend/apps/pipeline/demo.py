"""Two example stories, produced and published without a network or a key, to work on the app with."""

from django.conf import settings
from django.db import transaction
from django.db.models import Max

from apps.audio.models import Voice
from apps.audio.selectors import required_voices
from apps.content.models import Story
from apps.content.services import change_status
from apps.curriculum.models import Course, Unit, UnitText
from apps.publishing.models import Release
from apps.publishing.services import publish_course

from .models import ValidationReport
from .providers import ProviderMisconfigured, llm_provider, tts_provider, word_analyzer
from .samples import Sample, load_samples, load_voices
from .services import approve_story
from .steps.annotate import annotate_story
from .steps.speak import speak_story
from .steps.write import write_story


@transaction.atomic
def make_demo_content() -> list[Release]:
    """Produce the stories that are missing and publish a new version of their courses."""
    if (settings.LLM_PROVIDER, settings.TTS_PROVIDER) != ("fake", "fake"):
        raise ProviderMisconfigured("Example stories are made with LLM_PROVIDER=fake and TTS_PROVIDER=fake only.")
    courses = {}
    for sample in load_samples():
        course = courses.setdefault(sample.course, Course.objects.get(code=sample.course))
        unit = _unit(course, sample)
        if not unit.stories.filter(brief=sample.brief).exists():
            _produce(course, unit, sample)
    Course.objects.filter(code__in=courses).update(is_published=True)
    return [publish_course(course, notes="Örnek içerik").release for course in courses.values()]


def _unit(course: Course, sample: Sample) -> Unit:
    values = sample.unit
    level = course.learning_language.levels.get(code=values["level"])
    unit = level.units.filter(title=values["title"]).first()
    if unit is None:
        last = level.units.aggregate(last=Max("order"))["last"] or 0
        unit = Unit(level=level, order=last + 1, title=values["title"], premise=values["premise"], is_published=True)
        unit.full_clean()
        unit.save()
        UnitText.objects.create(unit=unit, language=course.support_language, **values["text"])
    return unit


def _produce(course: Course, unit: Unit, sample: Sample) -> None:
    last = unit.stories.aggregate(last=Max("order"))["last"] or 0
    story = Story.objects.create(unit=unit, order=last + 1, title="-", brief=sample.brief)
    write_story(story, llm_provider(), word_analyzer())
    annotate_story(story, course.support_language, llm_provider())
    for voice in _voices(course, story):
        speak_story(story, voice, tts_provider())
    ValidationReport.objects.create(story=story, passed=True, metrics={"source": "sample"})
    change_status(story, Story.Status.IN_REVIEW)
    approve_story(story)


def _voices(course: Course, story: Story) -> list[Voice]:
    """The voices of the language; a language without one gets the humming voices of the samples."""
    if not required_voices(story):
        for values in load_voices(course.code):
            Voice.objects.create(language=course.learning_language, provider=Voice.Provider.FAKE, **values)
    return required_voices(story)
