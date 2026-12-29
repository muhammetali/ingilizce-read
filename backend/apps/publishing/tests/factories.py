from apps.curriculum.models import Course
from apps.curriculum.tests.factories import make_language
from apps.publishing.models import Release


def make_course(**values) -> Course:
    language = make_language()
    defaults = {"code": language.code, "learning_language": language, "title": "Course"}
    return Course.objects.create(**{**defaults, "support_language": make_language(), **values})


def make_release(course: Course, version: int, **values) -> Release:
    defaults = {"manifest_path": f"v1/{version}.json", "manifest_hash": "0" * 64, "manifest": {"version": version}}
    return Release.objects.create(course=course, version=version, **{**defaults, **values})
