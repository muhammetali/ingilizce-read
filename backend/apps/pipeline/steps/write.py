"""From the note on a story to its sentences and words."""

import json

from django.db import transaction

from apps.content.models import Story, Token
from apps.content.services import SentenceDraft, replace_sentences
from apps.curriculum.models import Language, Lexeme, PartOfSpeech
from apps.pipeline.answers import StoryDraft
from apps.pipeline.language.sentences import split_sentences
from apps.pipeline.language.text import normalize_text
from apps.pipeline.language.tokenize import TokenSpan, tokenize
from apps.pipeline.models import LlmCall
from apps.pipeline.providers.base import LlmProvider, WordAnalyzer, WordForm


@transaction.atomic
def write_story(story: Story, llm: LlmProvider, analyzer: WordAnalyzer) -> None:
    """Let the model write, then cut the text into sentences and words: where a word ends is decided here."""
    request = {"level": story.unit.level.code, "series": story.unit.premise, "story": story.brief}
    draft = llm.generate(
        system="", user=json.dumps(request, ensure_ascii=False), schema=StoryDraft, purpose=LlmCall.Purpose.STORY
    ).parsed
    story.title = normalize_text(draft.title)
    story.save(update_fields=("title", "updated_at"))
    replace_sentences(story, sentence_drafts(story, draft.paragraphs, analyzer))


def sentence_drafts(story: Story, paragraphs: list[str], analyzer: WordAnalyzer) -> list[SentenceDraft]:
    language, longest = story.language, story.unit.level.max_sentence_words
    drafts = []
    for number, paragraph in enumerate(paragraphs):
        for text in split_sentences(normalize_text(paragraph), language.code, longest):
            spans = tokenize(text, language.code)
            forms = analyzer.analyze(text, [span.text for span in spans])
            tokens = [_token(span, form, language) for span, form in zip(spans, forms, strict=True)]
            drafts.append(SentenceDraft(number, text, tokens))
    return drafts


def _token(span: TokenSpan, form: WordForm, language: Language) -> Token:
    return Token(
        text=span.text,
        start=span.start,
        end=span.end,
        lemma=form.lemma,
        pos=form.pos,
        is_contraction="'" in span.text and form.pos != PartOfSpeech.PROPN,
        lexeme=_lexeme(span, form, language),
    )


def _lexeme(span: TokenSpan, form: WordForm, language: Language) -> Lexeme | None:
    """The dictionary word. Names and numbers written in digits have none."""
    if form.pos == PartOfSpeech.PROPN or span.text[0].isdigit():
        return None
    lexeme, _ = Lexeme.objects.get_or_create(
        language=language, lemma=form.lemma, pos=form.pos, defaults={"source": "story"}
    )
    return lexeme
