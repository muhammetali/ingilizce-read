import signal

from django.core.management.base import BaseCommand

from apps.pipeline.worker import Worker


class Command(BaseCommand):
    help = "Works off the jobs of the production line until it is told to stop."

    def handle(self, *args, **options):
        worker = Worker()
        for number in (signal.SIGTERM, signal.SIGINT):
            signal.signal(number, worker.stop)
        worker.run()
