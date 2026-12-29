"""The meanings, translations, remarks and questions of a story, for the readers of one language."""

import json

from django.conf import settings
from django.db import transaction

from apps.assessment.models import Question, QuestionText
from apps.content.models import (
    Chunk,
    ChunkGloss,
    Sentence,
    SentenceNote,
    SentenceTranslation,
    Story,
    StoryText,
    TokenGloss,
)
from apps.content.services import replace_chunks
from apps.curriculum.models import Language, Lexeme, LexemeGloss
from apps.curriculum.selectors import support_languages
from apps.pipeline.answers import SentenceAnswer, StoryAnnotation
from apps.pipeline.errors import ProductionError
from apps.pipeline.models import Job, LlmCall
from apps.pipeline.providers import llm_provider
from apps.pipeline.providers.base import LlmProvider

from .base import Context, Step


class AnnotationError(ProductionError):
    """The answer does not fit the story."""

    panel_text = "Modelin açıklaması hikâyeye uymuyor."


def annotate_story(story: Story, language: Language, llm: LlmProvider) -> None:
    sentences = list(story.sentences.prefetch_related("tokens__lexeme"))
    lexemes = _lexemes(sentences)
    answer = llm.generate(
        system="",
        user=json.dumps(_request(story, sentences, language), ensure_ascii=False),
        schema=StoryAnnotation,
        purpose=LlmCall.Purpose.ANNOTATION,
    ).parsed
    if problems := annotation_problems(sentences, lexemes, answer):
        raise AnnotationError(" ".join(problems))
    with transaction.atomic():
        _forget(story, language)
        StoryText.objects.create(story=story, language=language, title=answer.title)
        for sentence, part in zip(sentences, answer.sentences, strict=True):
            _write_sentence(sentence, part, language)
        _write_questions(story, language, answer)
        # A dictionary word keeps the meaning it got with an earlier story.
        LexemeGloss.objects.bulk_create(
            [
                LexemeGloss(lexeme=lexemes[entry.lexeme], language=language, gloss=entry.gloss)
                for entry in answer.lexemes
                if not lexemes[entry.lexeme].glosses.filter(language=language).exists()
            ]
        )


def _request(story: Story, sentences: list[Sentence], language: Language) -> dict:
    return {
        "level": story.unit.level.code,
        "support_language": language.name,
        "sentences": [
            {
                "index": sentence.index,
                "text": sentence.text,
                "tokens": [{"index": token.index, "text": token.text} for token in sentence.tokens.all()],
            }
            for sentence in sentences
        ],
        "lexemes": sorted(_lexemes(sentences)),
    }


def _forget(story: Story, language: Language) -> None:
    """Remove what an earlier run wrote."""
    story.texts.filter(language=language).delete()
    story.questions.all().delete()
    for model, path in (
        (SentenceTranslation, "sentence"),
        (SentenceNote, "sentence"),
        (TokenGloss, "token__sentence"),
    ):
        model.objects.filter(**{f"{path}__story": story}, language=language).delete()


def annotation_problems(sentences: list[Sentence], lexemes: dict[str, Lexeme], answer: StoryAnnotation) -> list[str]:
    """Where the answer does not match the story, in words the model can work with."""
    if [part.index for part in answer.sentences] != [sentence.index for sentence in sentences]:
        return [f"The story has the sentences 0-{len(sentences) - 1}; each must be there once, in order."]
    problems = []
    for sentence, part in zip(sentences, answer.sentences, strict=True):
        count = len(sentence.tokens.all())
        if [token.index for token in part.tokens] != list(range(count)):
            problems.append(f"Sentence {sentence.index} has the words 0-{count - 1}; each needs one meaning, in order.")
        free_from = 0
        for chunk in part.chunks:
            if not free_from <= chunk.start < chunk.end < count:
                problems.append(f"Sentence {sentence.index}: the chunk {chunk.start}-{chunk.end} is not possible.")
            free_from = chunk.end + 1
    for number, question in enumerate(answer.questions):
        count = Question.OPTION_COUNTS[question.kind]
        if len(set(question.options)) != count or len(question.options) != count:
            problems.append(f"Question {number} needs {count} different options.")
        if len(question.options_support) != len(question.options):
            problems.append(f"Question {number}: every option needs its translation.")
        if not 0 <= question.answer < count:
            problems.append(f"Question {number}: the answer is not one of the options.")
        if not 0 <= question.evidence_sentence < len(sentences):
            problems.append(f"Question {number}: there is no sentence {question.evidence_sentence}.")
    if sorted(entry.lexeme for entry in answer.lexemes) != sorted(lexemes):
        problems.append("Every listed dictionary form needs one general meaning.")
    return problems


def _lexemes(sentences: list[Sentence]) -> dict[str, Lexeme]:
    tokens = (token for sentence in sentences for token in sentence.tokens.all())
    return {token.lexeme.key: token.lexeme for token in tokens if token.lexeme}


def _write_sentence(sentence: Sentence, part: SentenceAnswer, language: Language) -> None:
    SentenceTranslation.objects.create(sentence=sentence, language=language, text=part.translation)
    if part.note:
        SentenceNote.objects.create(sentence=sentence, language=language, text=part.note)
    TokenGloss.objects.bulk_create(
        [
            TokenGloss(token=token, language=language, gloss=entry.gloss, note=entry.note or "")
            for token, entry in zip(sentence.tokens.all(), part.tokens, strict=True)
        ]
    )
    replace_chunks(
        sentence, [Chunk(start_token=chunk.start, end_token=chunk.end, kind=chunk.kind) for chunk in part.chunks]
    )
    ChunkGloss.objects.bulk_create(
        [
            ChunkGloss(chunk=chunk, language=language, gloss=entry.gloss, note=entry.note or "")
            for chunk, entry in zip(sentence.chunks.all(), part.chunks, strict=True)
        ]
    )


def _write_questions(story: Story, language: Language, answer: StoryAnnotation) -> None:
    for index, entry in enumerate(answer.questions):
        question = Question(
            story=story,
            index=index,
            kind=entry.kind,
            prompt=entry.prompt,
            options=entry.options,
            answer=entry.answer,
            evidence_sentence=entry.evidence_sentence,
        )
        question.full_clean()
        question.save()
        QuestionText.objects.create(
            question=question,
            language=language,
            prompt=entry.prompt_support,
            options=entry.options_support,
            explanation=entry.explanation,
        )


def _run(context: Context) -> None:
    story = context.job.story
    for language in support_languages(story.language):
        annotate_story(story, language, llm_provider())
        context.beat()


def _inputs(job: Job) -> object:
    story = job.story
    sentences = list(story.sentences.prefetch_related("tokens__lexeme"))
    return [
        settings.LLM_PROVIDER,
        *(_request(story, sentences, language) for language in support_languages(story.language)),
    ]


STEP = Step("annotate", _run, _inputs)
