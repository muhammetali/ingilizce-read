"""Small valid records. The language codes are invented, so a test cannot depend on a real course."""

from itertools import count

from apps.curriculum.models import Language, Level, Unit

_next = count(1).__next__


def make_language(**values) -> Language:
    number = _next()
    return Language.objects.create(**{"code": f"x-{number}", "name": f"Language {number}", **values})


def make_level(**values) -> Level:
    number = _next()
    defaults = {
        "code": f"L{number}",
        "order": number,
        "min_words": 60,
        "max_words": 120,
        "max_sentence_words": 10,
        "max_avg_sentence_words": 7,
        "max_new_lexemes": 6,
        "question_count": 3,
        "sample_text": "A short text.",
    }
    if "language" not in values:
        defaults["language"] = make_language()
    return Level.objects.create(**{**defaults, **values})


def make_unit(**values) -> Unit:
    defaults = {"order": _next(), "title": "A New City"}
    if "level" not in values:
        defaults["level"] = make_level()
    return Unit.objects.create(**{**defaults, **values})
