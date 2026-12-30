"""Asks the language model for a job, and keeps what was asked, what came back and what it cost."""

import time
from collections.abc import Callable

from django.conf import settings
from pydantic import BaseModel

from .models import Job, LlmCall
from .prompts import Prompt
from .providers.base import LlmAnswerInvalid, LlmProvider, LlmRefused, LlmUsage, ProviderError

BEAT_SECONDS = 15


class ModelCalls:
    """The language model as the steps see it."""

    def __init__(self, provider: LlmProvider, job: Job, beat: Callable[[], None]) -> None:
        self._provider = provider
        self._job = job
        self._beat = beat

    def ask[T: BaseModel](self, prompt: Prompt, schema: type[T], purpose: LlmCall.Purpose) -> T:
        started = time.monotonic()
        usage, error = LlmUsage(), ""
        try:
            result = self._provider.generate(
                system=prompt.system, user=prompt.user, schema=schema, purpose=purpose, beat=self._now_and_then()
            )
        except ProviderError as problem:
            error = str(problem)
            if isinstance(problem, LlmRefused | LlmAnswerInvalid):
                usage = problem.usage
            raise
        else:
            usage = result.usage
            return result.parsed
        finally:
            LlmCall.objects.create(
                job=self._job,
                purpose=purpose,
                provider=settings.LLM_PROVIDER,
                model=usage.model or settings.LLM_MODEL,
                input_tokens=usage.input_tokens,
                output_tokens=usage.output_tokens,
                cache_read_tokens=usage.cache_read_tokens,
                stop_reason=usage.stop_reason,
                duration_ms=round((time.monotonic() - started) * 1000),
                request={
                    "prompt": f"{prompt.name} v{prompt.version}",
                    "system": prompt.system,
                    "user": prompt.user,
                },
                response={"text": usage.text, "error": error},
            )

    def _now_and_then(self) -> Callable[[], None]:
        """The answer comes in thousands of pieces; the database needs to hear of it a few times a minute only."""
        last = time.monotonic()

        def beat() -> None:
            nonlocal last
            if time.monotonic() - last >= BEAT_SECONDS:
                last = time.monotonic()
                self._beat()

        return beat
