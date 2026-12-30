import pytest

from apps.pipeline import model_calls
from apps.pipeline.answers import StoryDraft
from apps.pipeline.models import LlmCall
from apps.pipeline.prompts import FOLDER, Prompt, _template, fill
from apps.pipeline.providers.base import LlmAnswerInvalid, LlmResult, LlmUsage, ProviderUnavailable

from .factories import make_calls

ANSWER = StoryDraft(title="A Bus", paragraphs=["A bus stops."], summary="A bus.")
PROMPT = Prompt("write_story", 3, "Be ğood.", "A bus")
USAGE = LlmUsage(
    model="big-1", text="{}", input_tokens=10, output_tokens=20, cache_read_tokens=5, stop_reason="end_turn"
)


class Provider:
    def __init__(self, result, beats=0):
        self.result = result
        self.beats = beats

    def generate(self, *, beat, **_):
        for _ in range(self.beats):
            beat()
        if isinstance(self.result, Exception):
            raise self.result
        return self.result


def ask(provider, **values):
    return make_calls(provider, **values).ask(PROMPT, StoryDraft, LlmCall.Purpose.STORY)


@pytest.mark.django_db
def test_a_call_is_kept_with_its_request_answer_and_cost():
    assert ask(Provider(LlmResult(ANSWER, USAGE))) == ANSWER
    call = LlmCall.objects.get()
    assert (call.model, call.input_tokens, call.output_tokens, call.cache_read_tokens) == ("big-1", 10, 20, 5)
    assert call.request == {"prompt": "write_story v3", "system": "Be ğood.", "user": "A bus"}
    assert call.response == {"text": "{}", "error": ""}


@pytest.mark.django_db
def test_an_answer_of_no_use_was_paid_for_too():
    with pytest.raises(LlmAnswerInvalid):
        ask(Provider(LlmAnswerInvalid("title: too long", USAGE)))
    call = LlmCall.objects.get()
    assert (call.output_tokens, call.response) == (20, {"text": "{}", "error": "title: too long"})


@pytest.mark.django_db
def test_a_call_that_never_reached_the_model_names_the_one_that_was_meant(settings):
    settings.LLM_MODEL = "big-2"
    with pytest.raises(ProviderUnavailable):
        ask(Provider(ProviderUnavailable("busy")))
    call = LlmCall.objects.get()
    assert (call.model, call.output_tokens, call.response["error"]) == ("big-2", 0, "busy")


@pytest.mark.django_db
def test_the_job_shows_that_it_lives_but_not_with_every_piece(monkeypatch):
    clock = iter(range(1000))  # every look at the clock is a second later
    monkeypatch.setattr(model_calls.time, "monotonic", lambda: next(clock))
    beats = []
    ask(Provider(LlmResult(ANSWER), beats=100), beat=lambda: beats.append(1))
    assert 3 <= len(beats) <= 100 / model_calls.BEAT_SECONDS


# Prompts


@pytest.mark.parametrize("name", sorted(path.stem for path in FOLDER.glob("*.md")))
def test_every_prompt_has_a_version_and_both_parts(name):
    prompt = _template(name)
    assert prompt.version >= 1
    assert prompt.system
    assert prompt.user


def test_a_prompt_is_not_sent_with_a_blank_or_without_a_value():
    with pytest.raises(ValueError, match="brief"):
        fill("write_story", level="A1")
    with pytest.raises(ValueError, match="mood"):
        fill("repair_story", mood="good")
