"""From the note on a story to its sentences and words."""

from collections.abc import Callable, Iterable
from dataclasses import dataclass

from django.conf import settings
from django.db import transaction

from apps.content.models import Story, Token
from apps.content.services import SentenceDraft, replace_sentences
from apps.curriculum.models import GrammarTopic, Language, Lexeme, PartOfSpeech
from apps.curriculum.selectors import support_languages
from apps.pipeline import prompts
from apps.pipeline.answers import StoryDraft
from apps.pipeline.errors import ProductionError
from apps.pipeline.language.rules import rules_of
from apps.pipeline.language.sentences import split_sentences
from apps.pipeline.language.text import normalize_text
from apps.pipeline.language.tokenize import TokenSpan, tokenize
from apps.pipeline.language.words import WordForm, word_forms
from apps.pipeline.model_calls import ModelCalls
from apps.pipeline.models import Job, LlmCall
from apps.pipeline.providers import llm_provider, parser
from apps.pipeline.providers.base import Parser, ProviderError
from apps.pipeline.validators import CheckedSentence, Findings, Severity, check
from apps.pipeline.validators.vocabulary import MAX_PROPER_NAMES, MIN_TARGET_USES

from .base import Context, Step
from .check import subject_of

MAX_REPAIRS = 2


class WritingError(ProductionError):
    """The text cannot be cut into sentences and words."""

    panel_text = "Modelin yazdığı metin kullanılamıyor."


@dataclass(frozen=True)
class _Version:
    answer: StoryDraft
    sentences: list[SentenceDraft]
    findings: Findings

    @property
    def error_count(self) -> int:
        return sum(issue.severity == Severity.ERROR for issue in self.findings.issues)

    def is_better_than(self, other: _Version) -> bool:
        mine, theirs = self.findings.metrics["known_ratio"], other.findings.metrics["known_ratio"]
        return (self.error_count, -mine) < (other.error_count, -theirs)


def write_story(
    story: Story, model: ModelCalls, parser: Parser, log: Callable[[str], None] = lambda line: None
) -> None:
    """Let the model write, and correct what the checks find. A story that still does not pass is left to its reviewer.

    The text is cut into sentences and words here: where a word ends is decided by this code and not by the model.
    """
    best = _read(story, model.ask(_writing_prompt(story), StoryDraft, LlmCall.Purpose.STORY), parser)
    log(f"Yazıldı: {best.error_count} hata")
    for number in range(1, MAX_REPAIRS + 1):
        if best.findings.passed:
            break
        try:
            answer = model.ask(_repair_prompt(story, best), StoryDraft, LlmCall.Purpose.REPAIR)
            repaired = _read(story, answer, parser)
        except (ProviderError, WritingError) as error:
            # There is a story; it is worth more than the reason why it did not get better.
            log(f"{number}. onarım olmadı: {error}")
            break
        log(f"{number}. onarım: {repaired.error_count} hata")
        if not repaired.is_better_than(best):
            break  # another round would ask the same again
        best = repaired
    with transaction.atomic():
        story.title = normalize_text(best.answer.title)
        story.summary = normalize_text(best.answer.summary)
        story.save(update_fields=("title", "summary", "updated_at"))
        replace_sentences(story, best.sentences)


def _writing_prompt(story: Story) -> prompts.Prompt:
    level, language = story.unit.level, story.language
    rules = rules_of(language.code)
    earlier = story.unit.stories.filter(order__lt=story.order).exclude(summary="").order_by("order")
    return prompts.fill(
        "write_story",
        **_level_rules(story),
        support_languages=", ".join(support.name for support in support_languages(language)) or "other languages",
        max_avg_sentence_words=f"{float(level.max_avg_sentence_words):g}",
        allowed_grammar=_titles(language.grammar_topics.filter(intro_level__order__lte=level.order)),
        min_target_uses=MIN_TARGET_USES,
        max_names=MAX_PROPER_NAMES,
        numbers="Digits are fine for large numbers." if level.digits_allowed else "Write numbers as words.",
        abbreviations=", ".join(f"{word}." for word in sorted(rules.abbreviations)),
        spelling=rules.spelling,
        premise=story.unit.premise or "none",
        earlier=" ".join(earlier.values_list("summary", flat=True)) or "nothing yet",
        brief=story.brief,
    )


def _repair_prompt(story: Story, version: _Version) -> prompts.Prompt:
    paragraphs: dict[int, list[str]] = {}
    for index, sentence in enumerate(version.sentences):
        paragraphs.setdefault(sentence.paragraph_index, []).append(f"[{index}] {sentence.text}")
    return prompts.fill(
        "repair_story",
        **_level_rules(story),
        title=version.answer.title,
        summary=version.answer.summary,
        numbered_story="\n".join(" ".join(sentences) for sentences in paragraphs.values()),
        findings="\n".join(
            f"- {'The whole story' if issue.sentence_index is None else f'Sentence {issue.sentence_index}'}"
            f" ({issue.code}, {issue.severity}): {issue.message}"
            for issue in version.findings.issues
        ),
    )


def _level_rules(story: Story) -> dict[str, object]:
    level, language = story.unit.level, story.language
    return {
        "learning_language": language.name,
        "level": level.code,
        "min_words": level.min_words,
        "max_words": level.max_words,
        "max_sentence_words": level.max_sentence_words,
        "forbidden_grammar": _titles(language.grammar_topics.filter(intro_level__order__gt=level.order)),
        "target_words": ", ".join(sorted(lexeme.lemma for lexeme in story.target_lexemes.all())) or "none",
    }


def _titles(topics: Iterable[GrammarTopic]) -> str:
    return "; ".join(topic.title for topic in topics) or "none"


def _read(story: Story, answer: StoryDraft, parser: Parser) -> _Version:
    """Cut what the model wrote into sentences and words, and check it."""
    language, longest = story.language, story.unit.level.max_sentence_words
    try:
        texts = [
            (number, text)
            for number, paragraph in enumerate(answer.paragraphs)
            for text in split_sentences(normalize_text(paragraph), language.code, longest)
        ]
    except ValueError as error:
        raise WritingError(str(error)) from error
    spans = [tokenize(text, language.code) for _, text in texts]
    if not all(spans) or not texts:
        raise WritingError("There is no story, or a sentence without a word.")
    parsed = parser.parse([text for _, text in texts], language.code)
    forms = word_forms(list(zip(spans, parsed, strict=True)), language.code)
    words = [[_token(*word, language) for word in zip(*pair, strict=True)] for pair in zip(spans, forms, strict=True)]
    checked = [
        CheckedSentence(index, text, tokens, pieces)
        for index, ((_, text), tokens, pieces) in enumerate(zip(texts, words, parsed, strict=True))
    ]
    drafts = [SentenceDraft(number, text, tokens) for (number, text), tokens in zip(texts, words, strict=True)]
    return _Version(answer, drafts, check(subject_of(story, checked)))


def _token(span: TokenSpan, form: WordForm, language: Language) -> Token:
    return Token(
        text=span.text,
        start=span.start,
        end=span.end,
        lemma=form.lemma,
        pos=form.pos,
        is_contraction=form.is_contraction,
        lexeme=_lexeme(form, language),
    )


def _lexeme(form: WordForm, language: Language) -> Lexeme | None:
    """The dictionary word. Names and numbers written in digits have none."""
    if form.pos == PartOfSpeech.PROPN or any(character.isdigit() for character in form.lemma):
        return None
    same_lemma = language.lexemes.filter(lemma=form.lemma).select_related("level")
    if exact := same_lemma.filter(pos=form.pos).first():
        return exact
    # The parser may have the part of speech wrong. A word list that knows the word as something else is right.
    if listed := same_lemma.filter(level__isnull=False).order_by("level__order", "pos").first():
        return listed
    return Lexeme.objects.create(language=language, lemma=form.lemma, pos=form.pos, source=Lexeme.FROM_STORY)


def _run(context: Context) -> None:
    write_story(context.job.story, ModelCalls(llm_provider(), context.job, context.beat), parser(), context.log)


def _inputs(job: Job) -> object:
    prompt = _writing_prompt(job.story)
    return [
        *(settings.LLM_PROVIDER, settings.LLM_MODEL, settings.LLM_EFFORT, settings.PARSER_PROVIDER),
        *(prompt.system, prompt.user, prompts.version_of("repair_story")),
    ]


STEP = Step("write", _run, _inputs)
