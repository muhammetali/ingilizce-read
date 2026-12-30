from django.core.management.base import BaseCommand, CommandError

from apps.publishing.integrity import broken_files


class Command(BaseCommand):
    help = "Looks whether every sound and every published file is there and is the one the database knows."

    def handle(self, *args, **options):
        problems = list(broken_files())
        for problem in problems:
            self.stderr.write(problem)
        if problems:
            raise CommandError(f"{len(problems)} files are missing or damaged.")
        self.stdout.write("Every file is in its place.")
