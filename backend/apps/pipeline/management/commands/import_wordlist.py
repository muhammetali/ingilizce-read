import sys
from pathlib import Path

from django.core.management.base import BaseCommand, CommandError

from apps.curriculum.models import Language
from apps.curriculum.services import grade_words
from apps.pipeline.language.words import listed_form
from apps.pipeline.wordlists import READERS


class Command(BaseCommand):
    help = (
        "Gives the words of a language the levels of a published list. It can run again, also with a newer version of "
        "the list: words that people or other lists have graded keep their level."
    )

    def add_arguments(self, parser):
        parser.add_argument("file", help="as it was downloaded; - reads the standard input")
        parser.add_argument("--language", required=True, help="the code of the language")
        parser.add_argument("--source", required=True, choices=sorted(READERS), help="which list it is")

    def handle(self, *args, file, language, source, **options):
        try:
            spoken = Language.objects.get(code=language)
            grades = {level.code: level for level in spoken.levels.all()}
            levels = {}
            content = sys.stdin.buffer.read() if file == "-" else Path(file).read_bytes()
            for word in READERS[source](content):
                if word.level not in grades:
                    raise ValueError(f"{word.headword!r} is of level {word.level}, which the language does not have.")
                key = (listed_form(word.headword, language), word.pos)
                # Two spellings of one word: who knows one of them knows the word.
                grade = grades[word.level]
                levels[key] = min(grade, levels.get(key, grade), key=lambda level: level.order)
        except (Language.DoesNotExist, OSError, ValueError) as error:
            raise CommandError(str(error)) from error
        count = grade_words(spoken, source, levels)
        self.stdout.write(f"{count['added']} added, {count['changed']} changed")
