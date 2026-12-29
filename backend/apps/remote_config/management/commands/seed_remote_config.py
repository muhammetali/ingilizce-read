from django.core.management.base import BaseCommand

from apps.remote_config.services import seed_remote_config


class Command(BaseCommand):
    help = "Adds the settings of the app that the database lacks."

    def handle(self, *args, **options):
        added = seed_remote_config()
        self.stdout.write("\n".join(f"{key} added" for key in added) or "Nothing to add.")
