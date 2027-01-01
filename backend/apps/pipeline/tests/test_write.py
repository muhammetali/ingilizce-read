"""Writing and repairing, with a model that gives prepared answers."""

import pytest

from apps.content.models import Story
from apps.curriculum.models import GrammarTopic, Lexeme
from apps.curriculum.tests.factories import make_language, make_level, make_unit
from apps.pipeline.answers import StoryDraft
from apps.pipeline.language.tokenize import tokenize
from apps.pipeline.models import LlmCall
from apps.pipeline.providers.base import (
    LlmRefused,
    LlmResult,
    LlmUsage,
    ParsedToken,
    ProviderRejected,
    ProviderUnavailable,
)
from apps.pipeline.steps.write import WritingError, _writing_prompt, write_story

from .factories import make_calls

pytestmark = pytest.mark.django_db
GOOD = "The bus is red. It stops here."
LONG = "The red bus stops here and there and here again."  # 10 words
Purpose = LlmCall.Purpose


class PlainParser:
    """Takes every word for a noun in its base form."""

    def parse(self, texts, language_code):
        return [
            [ParsedToken(t.start, t.end, t.text, t.text.lower(), "NOUN") for t in tokenize(text, language_code)]
            for text in texts
        ]


class Writer:
    """Gives its answers one after the other, and remembers what it was asked."""

    def __init__(self, *answers):
        self.answers = list(answers)
        self.requests = []

    def generate(self, *, system, user, schema, purpose, beat):
        self.requests.append((purpose, system, user))
        answer = self.answers.pop(0)
        if isinstance(answer, Exception):
            raise answer
        return LlmResult(StoryDraft(title="A Bus", paragraphs=answer, summary="A bus stops."))

    @property
    def purposes(self):
        return [purpose for purpose, *_ in self.requests]


@pytest.fixture
def story():
    level = make_level(
        language=make_language(code="en", name="English"),
        min_words=3,
        max_words=60,
        max_sentence_words=6,
        max_avg_sentence_words=6,
        min_known_ratio=0,
    )
    return Story.objects.create(unit=make_unit(level=level, premise="A town."), order=3, title="-", brief="A red bus.")


def write(story, writer):
    lines = []
    write_story(story, make_calls(writer), PlainParser(), lines.append)
    story.refresh_from_db()
    return lines


def text_of(story):
    return " ".join(story.sentences.values_list("text", flat=True))


def test_a_story_that_passes_is_not_touched_again(story):
    writer = Writer([GOOD])
    write(story, writer)
    assert writer.purposes == [Purpose.STORY]
    assert (story.title, story.summary, text_of(story)) == ("A Bus", "A bus stops.", GOOD)


def test_a_repair_hears_what_is_wrong_and_where(story):
    writer = Writer(["The bus is red.", LONG], ["The bus is red.", "It stops here."])
    lines = write(story, writer)
    assert writer.purposes == [Purpose.STORY, Purpose.REPAIR]
    _, system, user = writer.requests[1]
    assert "no sentence longer than 6 words" in system
    assert f"[0] The bus is red.\n[1] {LONG}" in user
    assert "- Sentence 1 (sentence_length, error): Cümle 10 kelime; en çok 6 olabilir." in user
    assert text_of(story) == GOOD
    assert lines == ["Yazıldı: 1 hata", "1. onarım: 0 hata"]


def test_after_two_repairs_the_reviewer_decides(story):
    writer = Writer([LONG] * 3, [LONG] * 2, [LONG, GOOD])
    write(story, writer)
    assert writer.purposes == [Purpose.STORY, Purpose.REPAIR, Purpose.REPAIR]
    assert text_of(story) == f"{LONG} {GOOD}"


def test_a_repair_that_does_not_help_is_thrown_away_and_not_asked_for_again(story):
    writer = Writer([LONG, GOOD], [LONG, LONG])
    write(story, writer)
    assert writer.purposes == [Purpose.STORY, Purpose.REPAIR]
    assert text_of(story) == f"{LONG} {GOOD}"


def test_a_draft_that_is_not_kept_leaves_no_word_in_the_dictionary(story):
    writer = Writer(["The zorb is red.", LONG], ["The bus is red.", "It stops here."])
    write(story, writer)
    assert text_of(story) == GOOD
    words = Lexeme.objects.filter(source=Lexeme.FROM_STORY)
    assert set(words.values_list("lemma", flat=True)) == {"the", "bus", "is", "red", "it", "stops", "here"}
    assert not words.filter(tokens__isnull=True).exists()


def test_a_writing_that_ends_badly_leaves_no_word_in_the_dictionary(story):
    with pytest.raises(RuntimeError, match="gone"):
        write(story, Writer(["The zorb is red.", LONG], RuntimeError("gone")))
    assert not story.sentences.exists()
    assert not Lexeme.objects.exists()


def test_the_words_of_a_text_go_out_of_the_dictionary_with_it(story):
    write(story, Writer(["The zorb is red."]))
    assert Lexeme.objects.filter(lemma="zorb", source=Lexeme.FROM_STORY).exists()
    other = Story.objects.create(unit=story.unit, order=4, title="-", brief="A red bus.")
    write(other, Writer(["The zorb is here."]))
    write(story, Writer([GOOD]))
    assert Lexeme.objects.filter(lemma="zorb").exists(), "the other story has it"
    write(other, Writer([GOOD]))
    assert not Lexeme.objects.filter(lemma="zorb").exists()
    assert not Lexeme.objects.filter(tokens__isnull=True).exists()


@pytest.mark.parametrize("problem", [ProviderUnavailable("busy"), ProviderRejected("no")])
def test_a_repair_that_fails_does_not_cost_the_story(story, problem):
    lines = write(story, Writer([LONG], problem))
    assert text_of(story) == LONG
    assert lines[-1] == f"1. onarım olmadı: {problem}"


def test_a_model_that_refuses_ends_the_step_and_leaves_the_story_alone(story):
    refusal = LlmRefused("refusal", LlmUsage(stop_reason="refusal", output_tokens=5))
    with pytest.raises(LlmRefused):
        write(story, Writer(refusal))
    assert not story.sentences.exists()
    assert LlmCall.objects.get().output_tokens == 5


@pytest.mark.parametrize("paragraphs", [[], ["A bus 🚌 stops."], ["..."]])
def test_a_text_that_cannot_be_read_is_an_error(story, paragraphs):
    with pytest.raises(WritingError):
        write(story, Writer(paragraphs))


def test_the_model_hears_about_the_earlier_stories_of_the_unit_only(story):
    for order, summary in ((1, "First."), (2, "Second."), (4, "Later.")):
        Story.objects.create(unit=story.unit, order=order, title="-", summary=summary)
    Story.objects.create(unit=make_unit(level=story.unit.level), order=1, title="-", summary="Elsewhere.")
    user = _writing_prompt(story).user
    assert "What happened in earlier stories: First. Second.\n" in user
    assert "Series: A town." in user
    assert "This story: A red bus." in user


def test_the_prompt_holds_the_rules_of_the_level(story):
    level = story.unit.level
    higher = make_level(language=level.language, order=level.order + 1)
    for order, (title, intro) in enumerate((("Present", level), ("Past", higher), ("Perfect", higher)), start=1):
        GrammarTopic.objects.create(
            language=level.language, code=title.lower(), title=title, intro_level=intro, order=order
        )
    story.target_lexemes.add(Lexeme.objects.create(language=level.language, lemma="ticket", pos="NOUN"))
    prompt = _writing_prompt(story)
    assert "Grammar you may use: Present.\n" in prompt.system
    assert "Grammar you must not use: Past; Perfect.\n" in prompt.system
    assert "- Length: 3 to 60 words.\n" in prompt.system
    assert "Keep the average near 6.\n" in prompt.system
    assert "Write numbers as words. Use only these abbreviations: Dr., Mr., Mrs., Ms.\n" in prompt.system
    assert prompt.user.endswith("Target words: ticket")
