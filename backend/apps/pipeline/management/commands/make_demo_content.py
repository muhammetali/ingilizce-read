from django.core.management.base import BaseCommand, CommandError

from apps.pipeline.demo import make_demo_content
from apps.pipeline.providers.base import ProviderMisconfigured


class Command(BaseCommand):
    help = "Produces the example stories that are missing and publishes a new version of their course."

    def handle(self, *args, **options):
        try:
            releases = make_demo_content()
        except ProviderMisconfigured as error:
            raise CommandError(str(error)) from error
        for release in releases:
            self.stdout.write(f"{release} published")
