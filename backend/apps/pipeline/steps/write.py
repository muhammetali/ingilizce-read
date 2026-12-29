"""From the note on a story to its sentences and words."""

import json

from django.conf import settings
from django.db import transaction

from apps.content.models import Story, Token
from apps.content.services import SentenceDraft, replace_sentences
from apps.curriculum.models import Language, Lexeme, PartOfSpeech
from apps.pipeline.answers import StoryDraft
from apps.pipeline.language.sentences import split_sentences
from apps.pipeline.language.text import normalize_text
from apps.pipeline.language.tokenize import TokenSpan, tokenize
from apps.pipeline.language.words import WordForm, word_forms
from apps.pipeline.models import Job, LlmCall
from apps.pipeline.providers import llm_provider, parser
from apps.pipeline.providers.base import LlmProvider, Parser

from .base import Context, Step


def write_story(story: Story, llm: LlmProvider, parser: Parser) -> None:
    """Let the model write, then cut the text into sentences and words: where a word ends is decided here."""
    request = _request(story)
    draft = llm.generate(
        system="", user=json.dumps(request, ensure_ascii=False), schema=StoryDraft, purpose=LlmCall.Purpose.STORY
    ).parsed
    drafts = sentence_drafts(story, draft.paragraphs, parser)
    with transaction.atomic():
        story.title = normalize_text(draft.title)
        story.save(update_fields=("title", "updated_at"))
        replace_sentences(story, drafts)


def _request(story: Story) -> dict:
    return {"level": story.unit.level.code, "series": story.unit.premise, "story": story.brief}


def sentence_drafts(story: Story, paragraphs: list[str], parser: Parser) -> list[SentenceDraft]:
    language, longest = story.language, story.unit.level.max_sentence_words
    texts = [
        (number, text)
        for number, paragraph in enumerate(paragraphs)
        for text in split_sentences(normalize_text(paragraph), language.code, longest)
    ]
    spans = [tokenize(text, language.code) for _, text in texts]
    forms = word_forms(
        list(zip(spans, parser.parse([text for _, text in texts], language.code), strict=True)), language.code
    )
    return [
        SentenceDraft(number, text, [_token(*word, language) for word in zip(spans, forms, strict=True)])
        for (number, text), spans, forms in zip(texts, spans, forms, strict=True)
    ]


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
    same_lemma = language.lexemes.filter(lemma=form.lemma)
    if exact := same_lemma.filter(pos=form.pos).first():
        return exact
    # The parser may have the part of speech wrong. A word list that knows the word as something else is right.
    if listed := same_lemma.filter(level__isnull=False).order_by("level__order", "pos").first():
        return listed
    return Lexeme.objects.create(language=language, lemma=form.lemma, pos=form.pos, source=Lexeme.FROM_STORY)


def _run(context: Context) -> None:
    write_story(context.job.story, llm_provider(), parser())


def _inputs(job: Job) -> object:
    level = job.story.unit.level
    return [settings.LLM_PROVIDER, settings.PARSER_PROVIDER, _request(job.story), level.max_sentence_words]


STEP = Step("write", _run, _inputs)
