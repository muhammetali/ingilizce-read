from django.core.management.base import BaseCommand

from apps.audio.services import seed_voices


class Command(BaseCommand):
    help = "Adds the voices that the database lacks. Needs the languages of seed_curriculum."

    def handle(self, *args, **options):
        self.stdout.write(f"Voice: {seed_voices()} added")
