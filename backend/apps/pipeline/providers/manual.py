"""A language model that is asked by hand: a request waits in a file until its answer lies beside it.

For stories that are written together with an assistant, without an API that is paid for by the word.
"""

import hashlib
import json
import time
from collections.abc import Callable
from pathlib import Path

from django.conf import settings
from pydantic import BaseModel, ValidationError

from .base import LlmAnswerInvalid, LlmResult, LlmUsage, ProviderUnavailable, in_words

LOOK_SECONDS = 1
PATIENCE_SECONDS = 6 * 60 * 60


def requests_folder() -> Path:
    return Path(settings.WORK_STORAGE_DIR) / "model-requests"


def open_request() -> Path | None:
    """What waits for an answer; the worker asks one thing at a time."""
    requests = sorted(requests_folder().glob("*.request.json"))
    return next((request for request in requests if not _answer_to(request).exists()), None)


def give(request: Path, answer: str) -> None:
    # Under another name first, or the worker reads half of it.
    draft = request.with_suffix(".draft")
    draft.write_text(answer)
    draft.rename(_answer_to(request))


def _answer_to(request: Path) -> Path:
    return request.with_name(request.name.replace(".request.", ".answer."))


class ManualLlm:
    """`<key>.request.json` holds what is asked for, `<key>.answer.json` takes the answer.

    An answer stays: the same request gets it again. The command `model_request` shows the one and gives the other.
    """

    def generate[T: BaseModel](
        self, *, system: str, user: str, schema: type[T], purpose: str, beat: Callable[[], None] = lambda: None
    ) -> LlmResult[T]:
        request = json.dumps(
            {"purpose": purpose, "system": system, "user": user, "schema": schema.model_json_schema()},
            ensure_ascii=False,
            indent=1,
        )
        key = hashlib.sha256(request.encode()).hexdigest()[:16]
        asked = requests_folder() / f"{key}.request.json"
        answered = _answer_to(asked)
        if not answered.exists():
            asked.parent.mkdir(parents=True, exist_ok=True)
            asked.write_text(request)
        try:
            _wait_for(answered, beat)
        finally:
            asked.unlink(missing_ok=True)
        usage = LlmUsage(model=settings.LLM_MODEL, text=answered.read_text(), stop_reason="end_turn")
        try:
            return LlmResult(schema.model_validate_json(usage.text), usage)
        except ValidationError as error:
            # Or whoever asks again would only get it again.
            answered.unlink()
            raise LlmAnswerInvalid(in_words(error), usage) from error


def _wait_for(file: Path, beat: Callable[[], None]) -> None:
    given_up = time.monotonic() + PATIENCE_SECONDS
    while not file.exists():
        if time.monotonic() > given_up:
            raise ProviderUnavailable(f"Nobody has answered {file.name}.")
        beat()
        time.sleep(LOOK_SECONDS)
