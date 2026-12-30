"""The Claude API. Its client repeats a request itself when the service is busy for a moment."""

from collections.abc import Callable

import anthropic
from django.conf import settings
from pydantic import BaseModel, ValidationError

from .base import (
    LlmAnswerInvalid,
    LlmRefused,
    LlmResult,
    LlmUsage,
    ProviderMisconfigured,
    ProviderRejected,
    ProviderUnavailable,
)

MAX_TOKENS = 64_000
"""For the thinking and the answer. Only what is used is paid for; an answer that hits the limit is lost."""
SILENCE_SECONDS = 120
"""Without a sign of life for so long, the connection is given up. While it thinks, the service sends one often."""


class AnthropicLlm:
    def __init__(self, client: anthropic.Anthropic | None = None) -> None:
        self._client = client or anthropic.Anthropic(api_key=settings.ANTHROPIC_API_KEY, timeout=SILENCE_SECONDS)

    def generate[T: BaseModel](
        self, *, system: str, user: str, schema: type[T], purpose: str, beat: Callable[[], None] = lambda: None
    ) -> LlmResult[T]:
        message = self._ask(system, user, schema, beat)
        usage = _usage(message)
        if message.stop_reason == "schema_enforcement_failed":
            raise LlmAnswerInvalid("The model found no answer in the form that was asked for.", usage)
        if message.stop_reason != "end_turn":
            details = getattr(message.stop_details, "category", None)
            raise LlmRefused(f"The model stopped with {message.stop_reason}, category {details}.", usage)
        try:
            return LlmResult(schema.model_validate_json(usage.text), usage)
        except ValidationError as error:
            raise LlmAnswerInvalid(_in_words(error), usage) from error

    def _ask(
        self, system: str, user: str, schema: type[BaseModel], beat: Callable[[], None]
    ) -> anthropic.types.Message:
        try:
            with self._client.messages.stream(
                model=settings.LLM_MODEL,
                max_tokens=MAX_TOKENS,
                system=system,
                messages=[{"role": "user", "content": user}],
                thinking={"type": "adaptive"},
                output_config={
                    "effort": settings.LLM_EFFORT,
                    # Lengths are not part of what the service enforces; they become hints, and are checked afterwards.
                    "format": {"type": "json_schema", "schema": anthropic.transform_schema(schema)},
                },
            ) as stream:
                for _ in stream:
                    beat()
                return stream.get_final_message()
        except (
            anthropic.AuthenticationError,
            anthropic.PaymentRequiredError,
            anthropic.PermissionDeniedError,
            anthropic.NotFoundError,
        ) as error:
            raise ProviderMisconfigured(str(error)) from error
        except (anthropic.BadRequestError, anthropic.RequestTooLargeError, anthropic.UnprocessableEntityError) as error:
            raise ProviderRejected(str(error)) from error
        except anthropic.APIError as error:
            raise ProviderUnavailable(str(error)) from error


def _usage(message: anthropic.types.Message) -> LlmUsage:
    texts = [block.text for block in message.content if block.type == "text"]
    return LlmUsage(
        model=message.model,
        text=texts[-1] if texts else "",
        input_tokens=message.usage.input_tokens + (message.usage.cache_creation_input_tokens or 0),
        output_tokens=message.usage.output_tokens,
        cache_read_tokens=message.usage.cache_read_input_tokens or 0,
        stop_reason=message.stop_reason or "",
    )


def _in_words(error: ValidationError) -> str:
    return "; ".join(f"{'.'.join(map(str, problem['loc']))}: {problem['msg']}" for problem in error.errors())
