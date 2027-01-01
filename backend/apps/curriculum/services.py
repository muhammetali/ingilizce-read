"""Changes to the curriculum that other apps and commands may ask for."""

import json
from collections import Counter
from collections.abc import Mapping
from pathlib import Path
from typing import Any

from django.db import models, transaction
from django.utils import timezone

from .models import (
    BannedTerm,
    Course,
    GrammarTopic,
    GrammarTopicText,
    Language,
    Level,
    LevelText,
    Lexeme,
    LexemeGloss,
)

SEED_DIR = Path(__file__).parent / "seed"


@transaction.atomic
def seed_curriculum(folder: Path = SEED_DIR) -> Counter[str]:
    """Add the records of the seed files that the database lacks, and count them by model.

    Existing records stay as they are: after the first run the database is the source, and the admin
    panel changes it. Only the basic words follow their file, unless the panel gave them another level.
    The files are one folder per taught language next to the two shared lists.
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
        add(Language, entry, code=entry.pop("code"))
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
        words = {
            (lemma, entry["pos"]): levels[entry["level"]]
            for entry in _read(language_folder / "words.json")
            for lemma in entry["lemmas"]
        }
        added["Lexeme"] += grade_words(language, Lexeme.BASIC, words).total()
        for term in _read(language_folder / "banned.json"):
            add(BannedTerm, {}, language=language, term=term)
    return +added


@transaction.atomic
def grade_words(language: Language, source: str, levels: Mapping[tuple[str, str], Level]) -> Counter[str]:
    """Give words the level that a list has for their base form and part of speech; count the added and the changed.

    The words of the same source follow the list. A word that a story brought before anyone knew its level becomes one
    of the list, also when the parser took it for another part of speech. All others keep their level, and none goes.
    """
    lowest: dict[str, Level] = {}
    for (lemma, _), level in levels.items():
        lowest[lemma] = min(level, lowest.get(lemma, level), key=lambda level: level.order)
    now, known, changed = timezone.now(), set(), []
    for word in language.lexemes.filter(lemma__in=lowest):
        key = (word.lemma, word.pos)
        known.add(key)
        waits = word.level_id is None and word.source == Lexeme.FROM_STORY
        level = levels.get(key) or (lowest[word.lemma] if waits else None)
        if level and (waits or word.source == source) and word.level_id != level.pk:
            word.level, word.source, word.updated_at = level, source, now
            changed.append(word)
    new = [
        Lexeme(language=language, lemma=lemma, pos=pos, level=level, source=source)
        for (lemma, pos), level in levels.items()
        if (lemma, pos) not in known
    ]
    for word in new:
        word.clean_fields(exclude=("language", "level"))
    Lexeme.objects.bulk_update(changed, ("level", "source", "updated_at"), batch_size=1000)
    Lexeme.objects.bulk_create(new, batch_size=1000)
    return Counter(added=len(new), changed=len(changed))


def keep_level_by_hand(lexeme: Lexeme) -> None:
    """Mark a word, not saved yet, whose level a person has set. No word list changes that level any more."""
    lexeme.source = Lexeme.MANUAL


def write_general_meaning(lexeme: Lexeme, language: Language, gloss: str, *, replace: bool) -> None:
    """Give a dictionary word its general meaning in a language. One that it has already stays unless replaced."""
    record, is_new = LexemeGloss.objects.get_or_create(lexeme=lexeme, language=language, defaults={"gloss": gloss})
    if replace and not is_new:
        record.gloss = gloss
        record.save()


def _read(path: Path) -> list[dict[str, Any]]:
    return json.loads(path.read_text(encoding="utf-8"))
