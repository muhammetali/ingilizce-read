from django.core.management.base import BaseCommand

from apps.curriculum.services import seed_curriculum


class Command(BaseCommand):
    help = "Adds the languages, courses, levels, grammar topics and basic words that the database lacks."

    def handle(self, *args, **options):
        added = seed_curriculum()
        if not added:
            self.stdout.write("Nothing to add.")
        for name, count in added.items():
            self.stdout.write(f"{name}: {count} added")
