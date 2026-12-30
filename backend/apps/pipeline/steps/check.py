"""What the checks say about the written story. A story that does not pass goes on: its reviewer decides."""

import hashlib
import json
from collections.abc import Sequence
from dataclasses import asdict

from django.conf import settings

from apps.assessment.models import Question
from apps.content.models import SentenceTranslation, Story, Token
from apps.curriculum.models import Language, Level
from apps.pipeline.language.tokenize import tokenize
from apps.pipeline.language.words import word_forms
from apps.pipeline.lexemes import find_lexeme, is_dictionary_word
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
            question_words=_question_words(story, parser),
            translations=_translations(story),
        )
    )
    earlier = story.validation_reports.first()
    accepted = {_identity(issue): issue["accepted"] for issue in (earlier.issues if earlier else ())}
    issues = [
        asdict(issue) | {"sentence": "" if issue.sentence_index is None else sentences[issue.sentence_index].text}
        for issue in findings.issues
    ]
    for issue in issues:
        # What a person has accepted stays accepted as long as it says the same about the same sentence.
        issue["accepted"] = accepted.get(_identity(issue))
    return ValidationReport.objects.create(
        story=story,
        passed=not open_errors(issues),
        metrics=findings.metrics,
        issues=issues,
        input_hash=text_hash(story),
    )


def text_hash(story: Story) -> str:
    """What the errors of a report depend on. With another hash than its story a report is out of date."""
    words = Token.objects.filter(sentence__story=story).order_by("sentence__index", "index")
    values = [
        *(_rules(story), list(story.sentences.values_list("text", flat=True))),
        [list(word) for word in words.values_list("lemma", "pos", "lexeme__lemma", "lexeme__level__code")],
    ]
    return hashlib.sha256(json.dumps(values).encode()).hexdigest()


def open_errors(issues: list[dict]) -> list[dict]:
    """The errors that nobody has accepted: with one of them the story cannot be approved."""
    return [issue for issue in issues if issue["severity"] == Severity.ERROR and not issue["accepted"]]


def _identity(issue: dict) -> tuple[str, str, str]:
    return issue["code"], issue["message"], issue["sentence"]


def subject_of(story: Story, sentences: Sequence[CheckedSentence], **values: object) -> Subject:
    """Sentences, stored or not, with the rules that hold for the story. `values` are other fields of the subject."""
    language = story.language
    return Subject(
        level=story.unit.level,
        language_code=language.code,
        sentences=sentences,
        targets=list(story.target_lexemes.all()),
        banned_terms=frozenset(language.banned_terms.filter(is_active=True).values_list("term", flat=True)),
        topics={topic.code: topic for topic in language.grammar_topics.select_related("intro_level")},
        **values,
    )


def _question_words(story: Story, parser: Parser) -> list[tuple[str, Level | None]]:
    language, texts = story.language, _question_texts(story)
    spans = [tokenize(text, language.code) for text in texts]
    forms = word_forms(list(zip(spans, parser.parse(texts, language.code), strict=True)), language.code)
    words = {form for sentence in forms for form in sentence if is_dictionary_word(form)}
    found = {form: find_lexeme(form, language) for form in words}
    return [(form.lemma, lexeme.level if lexeme else None) for form, lexeme in found.items()]


def _question_texts(story: Story) -> list[str]:
    """Without "True" and "False", which the app shows in the language of the reader."""
    return [
        text
        for question in story.questions.all()
        for text in (question.prompt, *(question.options if question.kind == Question.Kind.MCQ else ()))
    ]


def _translations(story: Story) -> list[tuple[Language, str]]:
    texts: dict[Language, list[str]] = {}
    for translation in SentenceTranslation.objects.filter(sentence__story=story).select_related("language"):
        texts.setdefault(translation.language, []).append(translation.text)
    return [(language, " ".join(lines)) for language, lines in texts.items()]


def _run(context: Context) -> None:
    report = check_story(context.job.story, parser())
    severities = [issue["severity"] for issue in report.issues]
    context.log(f"{severities.count(Severity.ERROR)} hata, {severities.count(Severity.WARNING)} uyarı")


def _rules(story: Story) -> list:
    """What the text is measured against."""
    names = [field.name for field in Level._meta.fields if field.editable]
    level = Level.objects.values_list(*names).get(pk=story.unit.level_id)
    return [[str(value) for value in level], sorted(lexeme.key for lexeme in story.target_lexemes.all())]


def _inputs(job: Job) -> object:
    story = job.story
    texts = [_question_texts(story), [text for _, text in _translations(story)]]
    return [settings.PARSER_PROVIDER, text_hash(story), *texts]


STEP = Step("check", _run, _inputs)
