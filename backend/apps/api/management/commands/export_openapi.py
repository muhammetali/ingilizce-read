from django.core.management.base import BaseCommand

from apps.api.openapi import openapi_document


class Command(BaseCommand):
    help = "Prints the OpenAPI document of the API, with the schemas of the published files."

    def handle(self, *args, **options):
        self.stdout.write(openapi_document(), ending="")
