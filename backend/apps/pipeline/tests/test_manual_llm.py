import json

import pytest

from apps.pipeline.answers import StoryDraft
from apps.pipeline.models import LlmCall
from apps.pipeline.providers import llm_provider, manual
from apps.pipeline.providers.base import LlmAnswerInvalid, ProviderUnavailable

DRAFT = {"title": "Ali’nin Çantası", "paragraphs": ["He has a bag."], "summary": "A bag."}


@pytest.fixture(autouse=True)
def folder(settings, tmp_path, monkeypatch):
    settings.LLM_PROVIDER = settings.LLM_MODEL = "manual"
    settings.WORK_STORAGE_DIR = tmp_path
    monkeypatch.setattr(manual, "LOOK_SECONDS", 0)
    return manual.requests_folder()


def ask(beat=lambda: None, user="Write a story."):
    return llm_provider().generate(
        system="You write.", user=user, schema=StoryDraft, purpose=LlmCall.Purpose.STORY, beat=beat
    )


def answering(folder, *answers):
    """Somebody who looks into the folder now and then, and answers what lies there."""
    left = list(answers)

    def beat():
        for request in folder.glob("*.request.json"):
            answer = left.pop(0)
            text = answer if isinstance(answer, str) else json.dumps(answer, ensure_ascii=False)
            request.with_name(request.name.replace("request", "answer")).write_text(text)

    return beat


def test_a_request_waits_until_its_answer_is_there(folder):
    seen = []

    def beat():
        seen.append([json.loads(request.read_text()) for request in folder.glob("*.request.json")])
        if len(seen) == 3:
            answering(folder, DRAFT)()

    result = ask(beat)
    assert result.parsed == StoryDraft(**DRAFT)
    assert (result.usage.model, json.loads(result.usage.text)) == ("manual", DRAFT)
    [request] = seen[0]
    assert (request["system"], request["user"], request["purpose"]) == ("You write.", "Write a story.", "story")
    assert set(request["schema"]["properties"]) == set(DRAFT)
    assert not list(folder.glob("*.request.json")), "nothing is left to be answered"


def test_the_same_request_gets_its_answer_again_and_another_one_does_not(folder):
    ask(answering(folder, DRAFT))
    assert ask(pytest.fail).parsed.title == DRAFT["title"]
    assert ask(answering(folder, DRAFT | {"title": "Two"}), user="Write another.").parsed.title == "Two"


@pytest.mark.parametrize("wrong", ["{", DRAFT | {"title": ""}, DRAFT | {"more": 1}])
def test_an_answer_of_the_wrong_form_is_refused_and_can_be_given_anew(folder, wrong):
    with pytest.raises(LlmAnswerInvalid) as refused:
        ask(answering(folder, wrong))
    assert refused.value.usage.text
    assert ask(answering(folder, DRAFT)).parsed.title == DRAFT["title"]


def test_a_job_that_is_cancelled_leaves_no_request_behind(folder):
    def cancelled():
        raise KeyboardInterrupt

    with pytest.raises(KeyboardInterrupt):
        ask(cancelled)
    assert not list(folder.iterdir())


def test_nobody_is_waited_for_for_ever(folder, monkeypatch):
    monkeypatch.setattr(manual, "PATIENCE_SECONDS", -1)
    with pytest.raises(ProviderUnavailable):
        ask()
    assert not list(folder.iterdir())
