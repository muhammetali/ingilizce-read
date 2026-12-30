"""The real client of the Claude API with a pretended network: nothing is sent and nothing is paid for."""

import json

import pytest

from apps.pipeline.answers import StoryDraft
from apps.pipeline.providers.base import (
    LlmAnswerInvalid,
    LlmRefused,
    ProviderMisconfigured,
    ProviderRejected,
    ProviderUnavailable,
)

pytestmark = pytest.mark.worker
ANSWER = {"title": "A Bus", "paragraphs": ["A bus stops."], "summary": "A bus."}


@pytest.fixture
def service(settings):
    """Answers every request with `reply`, and keeps the requests."""
    import anthropic
    import httpx2

    from apps.pipeline.providers.anthropic_llm import AnthropicLlm

    settings.LLM_MODEL, settings.LLM_EFFORT = "model-1", "medium"

    class Service:
        def __init__(self):
            self.requests = []
            self.reply = None

        def ask(self, **values):
            transport = httpx2.MockTransport(self._handle)
            client = anthropic.Anthropic(api_key="none", max_retries=0, http_client=httpx2.Client(transport=transport))
            return AnthropicLlm(client).generate(
                system="Be good.", user="A bus", schema=StoryDraft, purpose="story", **values
            )

        def _handle(self, request):
            self.requests.append(json.loads(request.content))
            if isinstance(self.reply, Exception):
                raise self.reply
            return self.reply

    return Service()


def stream(text, stop_reason="end_turn"):
    import httpx2

    usage = {"input_tokens": 7, "cache_creation_input_tokens": 3, "cache_read_input_tokens": 4, "output_tokens": 1}
    message = {
        **{"id": "m", "type": "message", "role": "assistant", "model": "model-1-served", "content": []},
        **{"stop_reason": None, "stop_sequence": None, "usage": usage},
    }
    pieces = [text[i : i + 10] for i in range(0, len(text), 10)]
    events = [
        {"type": "message_start", "message": message},
        {"type": "content_block_start", "index": 0, "content_block": {"type": "text", "text": ""}},
        *({"type": "content_block_delta", "index": 0, "delta": {"type": "text_delta", "text": p}} for p in pieces),
        {"type": "content_block_stop", "index": 0},
        {
            "type": "message_delta",
            "delta": {"stop_reason": stop_reason, "stop_sequence": None},
            "usage": {"output_tokens": 50},
        },
        {"type": "message_stop"},
    ]
    body = "".join(f"event: {event['type']}\ndata: {json.dumps(event)}\n\n" for event in events)
    return httpx2.Response(200, headers={"content-type": "text/event-stream"}, text=body)


def test_an_answer_comes_back_in_its_form_with_what_it_cost(service):
    service.reply = stream(json.dumps(ANSWER))
    result = service.ask()
    assert result.parsed == StoryDraft(**ANSWER)
    usage = result.usage
    assert (usage.model, usage.stop_reason) == ("model-1-served", "end_turn")
    assert (usage.input_tokens, usage.cache_read_tokens, usage.output_tokens) == (10, 4, 50)
    assert json.loads(usage.text) == ANSWER


def test_the_request_names_the_model_the_effort_and_the_form(service):
    service.reply = stream(json.dumps(ANSWER))
    service.ask()
    [request] = service.requests
    assert (request["model"], request["output_config"]["effort"], request["stream"]) == ("model-1", "medium", True)
    assert request["system"] == "Be good."
    schema = request["output_config"]["format"]["schema"]
    assert schema["properties"].keys() == ANSWER.keys()
    assert "maxLength" not in schema["properties"]["title"]  # the service does not know it


def test_the_caller_hears_that_the_answer_is_coming_in_and_can_end_it(service):
    service.reply = stream(json.dumps(ANSWER))
    beats = []
    service.ask(beat=lambda: beats.append(1))
    assert len(beats) > 5

    def stop():
        raise InterruptedError

    service.reply = stream(json.dumps(ANSWER))
    with pytest.raises(InterruptedError):
        service.ask(beat=stop)


@pytest.mark.parametrize("reason", ["refusal", "max_tokens", "model_context_window_exceeded"])
def test_an_answer_without_its_end_is_not_used(service, reason):
    service.reply = stream(json.dumps(ANSWER), reason)
    with pytest.raises(LlmRefused, match=reason) as raised:
        service.ask()
    assert raised.value.usage.output_tokens == 50


@pytest.mark.parametrize(
    ("text", "reason"),
    [
        ("", "schema_enforcement_failed"),
        ('{"title": "A', "end_turn"),
        (json.dumps({**ANSWER, "title": "x" * 81}), "end_turn"),
    ],
)
def test_an_answer_in_another_form_is_invalid_and_worth_another_try(service, text, reason):
    service.reply = stream(text, reason)
    with pytest.raises(LlmAnswerInvalid) as raised:
        service.ask()
    assert raised.value.try_again
    assert raised.value.usage.output_tokens == 50


@pytest.mark.parametrize(
    ("status", "error"),
    [
        (400, ProviderRejected),
        (413, ProviderRejected),
        (401, ProviderMisconfigured),
        (402, ProviderMisconfigured),
        (403, ProviderMisconfigured),
        (404, ProviderMisconfigured),
        (429, ProviderUnavailable),
        (500, ProviderUnavailable),
        (529, ProviderUnavailable),
    ],
)
def test_errors_of_the_service_become_our_own(service, status, error):
    import httpx2

    body = {"type": "error", "error": {"type": "some_error", "message": "No."}}
    service.reply = httpx2.Response(status, json=body)
    with pytest.raises(error):
        service.ask()


def test_a_network_that_is_down_is_unavailable(service):
    import httpx2

    service.reply = httpx2.ConnectError("down")
    with pytest.raises(ProviderUnavailable):
        service.ask()
