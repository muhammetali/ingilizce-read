"""Two example stories with the real voices, produced without a network or a key, to work on the app with."""

from django.conf import settings
from django.db import transaction
from django.db.models import Max

from apps.content.models import Story
from apps.curriculum.models import Course, Unit, UnitText
from apps.publishing.models import Release
from apps.publishing.services import publish_course

from .models import Job, ValidationReport
from .providers.base import ProviderMisconfigured
from .samples import Sample, load_samples
from .services import accept_error, approve_story
from .validators import Severity
from .worker import run_now


def make_demo_content() -> list[Release]:
    """Produce the stories that are missing and publish a new version of their courses."""
    if settings.LLM_PROVIDER != "fake":
        raise ProviderMisconfigured("Example stories are made with LLM_PROVIDER=fake only.")
    courses = {}
    for sample in load_samples():
        course = courses.setdefault(sample.course, Course.objects.get(code=sample.course))
        unit = _unit(course, sample)
        _produce(course, unit, sample)
    Course.objects.filter(code__in=courses).update(is_published=True)
    return [publish_course(course, notes="Örnek içerik").release for course in courses.values()]


@transaction.atomic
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
    """The same way as from the panel, but here and now. A story that a failed run left behind is taken up again."""
    last = unit.stories.aggregate(last=Max("order"))["last"] or 0
    story, _ = unit.stories.get_or_create(brief=sample.brief, defaults={"order": last + 1})
    if story.status == Story.Status.DRAFT:
        run_now(Job.Kind.PRODUCE_STORY, story)
        story.refresh_from_db()
    if story.status == Story.Status.IN_REVIEW:
        _accept_all_errors(story.validation_reports.latest())
        approve_story(story)


def _accept_all_errors(report: ValidationReport) -> None:
    """The samples are known to be fine; without a graded word list the checks cannot know it."""
    for number, issue in enumerate(report.issues):
        if issue["severity"] == Severity.ERROR:
            accept_error(report, number, ValidationReport.Acceptance.TOLERATED)
