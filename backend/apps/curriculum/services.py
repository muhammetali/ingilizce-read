"""Changes to the curriculum that other apps and commands may ask for."""

import json
from collections import Counter
from pathlib import Path
from typing import Any

from django.db import models, transaction

from .models import Course, GrammarTopic, GrammarTopicText, Language, Level, LevelText

SEED_DIR = Path(__file__).parent / "seed"


@transaction.atomic
def seed_curriculum(folder: Path = SEED_DIR) -> Counter[str]:
    """Add the records of the seed files that the database lacks, and count them by model.

    Existing records stay as they are: after the first run the database is the source, and the admin
    panel changes it. The files are one folder per taught language next to the two shared lists.
    """
    added: Counter[str] = Counter()

    def add(model: type[models.Model], values: dict[str, Any], **identity: Any) -> Any:
        existing = model.objects.filter(**identity).first()
        if existing:
            return existing
        record = model(**identity, **values)
        record.full_clean()
        record.save()
        added[model.__name__] += 1
        return record

    for entry in _read(folder / "languages.json"):
        add(Language, {"name": entry["name"], "direction": entry["direction"]}, code=entry["code"])
    languages = {language.code: language for language in Language.objects.all()}

    for entry in _read(folder / "courses.json"):
        pair = {
            "learning_language": languages[entry["learning_language"]],
            "support_language": languages[entry["support_language"]],
        }
        add(Course, {"title": entry["title"], **pair}, code=entry["code"])

    for language_folder in sorted(path for path in folder.iterdir() if path.is_dir()):
        language = languages[language_folder.name]
        levels = {}
        for entry in _read(language_folder / "levels.json"):
            texts = entry.pop("texts")
            code = entry.pop("code")
            levels[code] = level = add(Level, entry, language=language, code=code)
            for support, text in texts.items():
                add(LevelText, text, level=level, language=languages[support])
        for order, entry in enumerate(_read(language_folder / "grammar.json"), start=1):
            values = {"title": entry["title"], "intro_level": levels[entry["level"]], "order": order}
            topic = add(GrammarTopic, values, language=language, code=entry["code"])
            for support, text in entry["texts"].items():
                add(GrammarTopicText, text, topic=topic, language=languages[support])
    return added


def _read(path: Path) -> list[dict[str, Any]]:
    return json.loads(path.read_text(encoding="utf-8"))
