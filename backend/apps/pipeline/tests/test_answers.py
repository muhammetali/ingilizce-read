"""How long a text of the model may be. The field that keeps a text says it; the answers and the prompts follow."""

import re
from pathlib import Path

import pytest
from pydantic import BaseModel

from apps.assessment.models import Question, QuestionText
from apps.content.models import ChunkGloss, SentenceNote, Story, StoryText, TokenGloss
from apps.curriculum.models import LexemeGloss
from apps.pipeline import answers
from apps.pipeline.prompts import text_of

# Where each text of an answer is kept.
KEPT_IN = {
    (answers.StoryDraft, "title"): (Story, "title"),
    (answers.TokenAnswer, "gloss"): (TokenGloss, "gloss"),
    (answers.TokenAnswer, "note"): (TokenGloss, "note"),
    (answers.ChunkAnswer, "gloss"): (ChunkGloss, "gloss"),
    (answers.ChunkAnswer, "note"): (ChunkGloss, "note"),
    (answers.SentenceAnswer, "note"): (SentenceNote, "text"),
    (answers.QuestionAnswer, "prompt"): (Question, "prompt"),
    (answers.QuestionAnswer, "prompt_support"): (QuestionText, "prompt"),
    (answers.QuestionAnswer, "explanation"): (QuestionText, "explanation"),
    (answers.LexemeAnswer, "gloss"): (LexemeGloss, "gloss"),
    (answers.Questions, "title"): (StoryText, "title"),
}
# Kept in fields of any length: only the answer has a limit.
KEPT_WITHOUT_LIMIT = {
    (answers.StoryDraft, "paragraphs"),
    (answers.StoryDraft, "summary"),
    (answers.SentenceAnswer, "translation"),
    (answers.QuestionAnswer, "options"),
    (answers.QuestionAnswer, "options_support"),
}
# What the prompts say of lengths, in their order.
SAID = {
    "explain_story": [
        (TokenGloss, "gloss"),
        (TokenGloss, "note"),
        (ChunkGloss, "gloss"),
        (SentenceNote, "text"),
        (LexemeGloss, "gloss"),
    ],
    "ask_questions": [(QuestionText, "explanation")],
    "write_story": [],
    "repair_story": [],
}


def kept(model: type, name: str) -> int:
    return model._meta.get_field(name).max_length


def limits(answer: type[BaseModel]) -> dict[str, int]:
    """The longest text of every field of an answer that has one, also of a list of texts and of a text left out."""

    def longest(schema: dict) -> int | None:
        parts = [schema, schema.get("items", {}), *schema.get("anyOf", ())]
        return next((part["maxLength"] for part in parts if "maxLength" in part), None)

    found = {name: longest(schema) for name, schema in answer.model_json_schema()["properties"].items()}
    return {name: limit for name, limit in found.items() if limit}


ANSWERS = sorted({answer for answer, _ in KEPT_IN}, key=lambda answer: answer.__name__)


@pytest.mark.parametrize("answer", ANSWERS, ids=lambda answer: answer.__name__)
def test_an_answer_may_be_as_long_as_the_field_that_keeps_it(answer):
    wanted = {name: kept(*field) for (owner, name), field in KEPT_IN.items() if owner is answer}
    without = {name for owner, name in KEPT_WITHOUT_LIMIT if owner is answer}
    found = limits(answer)
    assert {name: limit for name, limit in found.items() if name not in without} == wanted
    assert without <= found.keys()


def test_the_answers_take_their_lengths_from_the_fields():
    """A number in the answers would be a second source, and the first to be forgotten."""
    source = re.sub(r'""".*?"""', "", Path(answers.__file__).read_text(encoding="utf-8"), flags=re.DOTALL)
    numbers = [int(number) for number in re.findall(r"_text\((\d+)\)", source)]
    fields = re.findall(r"_kept\((\w+), \"(\w+)\"\)", source)
    assert len(numbers) == len(KEPT_WITHOUT_LIMIT)
    assert len(fields) == len(KEPT_IN)


@pytest.mark.parametrize("name", sorted(SAID))
def test_a_prompt_names_the_lengths_of_the_fields(name):
    said = [int(number) for number in re.findall(r"at most (\d+) characters", text_of(name))]
    assert said == [kept(*field) for field in SAID[name]]
