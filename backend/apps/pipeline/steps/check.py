"""What the checks say about the written story. A story that does not pass goes on: its reviewer decides."""

from collections.abc import Sequence
from dataclasses import asdict

from django.conf import settings
from django.forms.models import model_to_dict

from apps.content.models import Story
from apps.pipeline.models import Job, ValidationReport
from apps.pipeline.providers import parser
from apps.pipeline.providers.base import Parser
from apps.pipeline.validators import CheckedSentence, Severity, Subject, check

from .base import Context, Step


def check_story(story: Story, parser: Parser) -> ValidationReport:
    """Look at the story as it is stored now and add a report."""
    sentences = list(story.sentences.prefetch_related("tokens__lexeme__level"))
    parsed = parser.parse([sentence.text for sentence in sentences], story.language.code)
    findings = check(
        subject_of(
            story,
            [
                CheckedSentence(sentence.index, sentence.text, list(sentence.tokens.all()), pieces)
                for sentence, pieces in zip(sentences, parsed, strict=True)
            ],
        )
    )
    return ValidationReport.objects.create(
        story=story,
        passed=findings.passed,
        metrics=findings.metrics,
        issues=[asdict(issue) for issue in findings.issues],
    )


def subject_of(story: Story, sentences: Sequence[CheckedSentence]) -> Subject:
    """Sentences, stored or not, with the rules that hold for the story."""
    language = story.language
    return Subject(
        level=story.unit.level,
        language_code=language.code,
        sentences=sentences,
        targets=list(story.target_lexemes.all()),
        banned_terms=frozenset(language.banned_terms.filter(is_active=True).values_list("term", flat=True)),
        topics={topic.code: topic for topic in language.grammar_topics.select_related("intro_level")},
    )


def _run(context: Context) -> None:
    report = check_story(context.job.story, parser())
    severities = [issue["severity"] for issue in report.issues]
    context.log(f"{severities.count(Severity.ERROR)} hata, {severities.count(Severity.WARNING)} uyarı")


def _inputs(job: Job) -> object:
    story = job.story
    rules = {name: str(value) for name, value in model_to_dict(story.unit.level).items()}
    targets = sorted(lexeme.key for lexeme in story.target_lexemes.all())
    return [settings.PARSER_PROVIDER, rules, targets, list(story.sentences.values_list("text", flat=True))]


STEP = Step("check", _run, _inputs)
