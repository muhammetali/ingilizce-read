import json
import sys
import time

from django.core.management.base import BaseCommand, CommandError

from apps.pipeline.providers import manual


class Command(BaseCommand):
    help = (
        "For stories that are written together with an assistant (LLM_PROVIDER=manual): shows what the production line "
        "asks for. Run it where the worker is, for example: docker exec -i litline-worker-1 python manage.py "
        "model_request --answer <answer.json"
    )

    def add_arguments(self, parser):
        parser.add_argument("--answer", action="store_true", help="first take the standard input as the answer")
        parser.add_argument("--wait", type=int, default=40, help="seconds to wait for a request")

    def handle(self, *args, answer, wait, **options):
        if answer:
            self.give(sys.stdin.read())
        given_up = time.monotonic() + wait
        while not (request := manual.open_request()):
            if time.monotonic() >= given_up:
                self.stdout.write("Nothing is asked.")
                return
            time.sleep(manual.LOOK_SECONDS)
        asked = json.loads(request.read_text())
        self.stdout.write(f"ASKED {asked['purpose']}\n\n{asked['system']}\n\n{asked['user']}\n")
        self.stdout.write(json.dumps(asked["schema"], ensure_ascii=False))

    def give(self, answer: str) -> None:
        try:
            json.loads(answer)
        except ValueError as error:
            raise CommandError(f"The answer is not JSON: {error}") from error
        request = manual.open_request()
        if not request:
            raise CommandError("Nothing is asked.")
        manual.give(request, answer)
