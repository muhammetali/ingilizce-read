"""The meanings, translations, remarks and questions of a story, for the readers of one language."""

import json
from collections.abc import Callable
from itertools import groupby

from django.conf import settings
from django.db import transaction
from pydantic import BaseModel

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
from apps.pipeline import prompts
from apps.pipeline.answers import ChunkAnswer, Explanation, QuestionAnswer, Questions, SentenceAnswer
from apps.pipeline.errors import ProductionError
from apps.pipeline.grammar_lists import allowed_grammar
from apps.pipeline.model_calls import ModelCalls
from apps.pipeline.models import Job, LlmCall
from apps.pipeline.providers import llm_provider
from apps.pipeline.providers.base import LlmAnswerInvalid

from .base import Context, Step

PART_WORDS = 250
"""A longer story is explained in parts of whole paragraphs, so that no answer becomes too long."""
MAX_TRIES = 2


class AnnotationError(ProductionError):
    """The model gave no answer that fits the story, although it heard what was wrong."""

    panel_text = "Modelin açıklaması hikâyeye uymuyor."
    try_again = False


class ExplainingLanguageError(AnnotationError):
    """The stories of a language are explained in one language, and this language has none or several."""

    def __init__(self, language: Language, count: int) -> None:
        super().__init__(f"There must be one language to explain in, and not {count}.")
        self.count = count
        self.panel_text = (
            f"“{language}” için {count} destek dili var. Öbekler ve sorular tek destek dilinde yazılır; "
            "ikincisini çevirecek adım gelene kadar bu dilde üretim yapılamaz."
            if count
            else "Bu dilin kursu yok."
        )


def annotate_story(story: Story, language: Language, model: ModelCalls) -> None:
    """Explain the story again, or for the first time. What a person corrected stays."""
    sentences = _sentences(story)
    explained, meanings = _explain(story, language, model, sentences, sentences)
    test = _ask(
        model,
        Questions,
        lambda problems: prompts.fill(
            "ask_questions",
            **_languages(story, language),
            question_count=story.unit.level.question_count,
            allowed_grammar=allowed_grammar(story),
            title=story.title,
            story=_numbered(sentences),
            problems=problems,
        ),
        lambda answer: question_problems(story, sentences, answer),
    )
    with transaction.atomic():
        _forget(story, language)
        if not story.texts.filter(language=language).exists():
            StoryText.objects.create(story=story, language=language, title=test.title)
        _write_explained(sentences, explained, meanings, language)
        _write_questions(story, language, test.questions)


def explain_new_sentences(story: Story, language: Language, model: ModelCalls) -> None:
    """Explain only the sentences that have no translation, such as one that was written anew."""
    sentences = _sentences(story)
    known = SentenceTranslation.objects.filter(sentence__story=story, language=language).values_list("sentence")
    new = [sentence for sentence in sentences if (sentence.pk,) not in set(known)]
    if new:
        explained, meanings = _explain(story, language, model, sentences, new)
        with transaction.atomic():
            _write_explained(new, explained, meanings, language)


def _sentences(story: Story) -> list[Sentence]:
    return list(story.sentences.prefetch_related("tokens__lexeme"))


def _explain(
    story: Story, language: Language, model: ModelCalls, sentences: list[Sentence], wanted: list[Sentence]
) -> tuple[list[SentenceAnswer], dict[Lexeme, str]]:
    """What the model says about the wanted sentences, and the general meanings of words that had none."""
    # A dictionary word keeps the meaning that it got with an earlier story.
    waiting = {key: lexeme for key, lexeme in _lexemes(wanted).items() if not _has_gloss(lexeme, language)}
    explained: list[SentenceAnswer] = []
    meanings: dict[str, str] = {}
    for part in _parts(wanted):
        lexemes = sorted(_lexemes(part).keys() & waiting.keys() - meanings.keys())
        answer = _ask(
            model,
            Explanation,
            lambda problems, part=part, lexemes=lexemes: prompts.fill(
                "explain_story",
                **_languages(story, language),
                story=_numbered(sentences),
                request=json.dumps(_request(part, lexemes), ensure_ascii=False),
                problems=problems,
            ),
            lambda answer, part=part, lexemes=lexemes: explanation_problems(part, lexemes, answer),
        )
        explained += answer.sentences
        given = {entry.lexeme: entry.gloss for entry in answer.lexemes}
        meanings |= {key: given[key] for key in lexemes}
    return explained, {waiting[key]: gloss for key, gloss in meanings.items()}


def _ask[T: BaseModel](
    model: ModelCalls, schema: type[T], prompt: Callable[[str], prompts.Prompt], problems_of: Callable[[T], list[str]]
) -> T:
    """Ask, and once more with what was wrong with the first answer."""
    problems: list[str] = []
    for _ in range(MAX_TRIES):
        try:
            answer = model.ask(prompt(_complaint(problems)), schema, LlmCall.Purpose.ANNOTATION)
        except LlmAnswerInvalid as error:
            problems = [str(error)]
            continue
        problems = problems_of(answer)
        if not problems:
            return answer
    raise AnnotationError(" ".join(problems))


def _complaint(problems: list[str]) -> str:
    if not problems:
        return ""
    lines = "\n".join(f"- {problem}" for problem in problems)
    return f"\nYour last answer could not be used:\n{lines}\nGive the whole answer again with this corrected."


def _parts(sentences: list[Sentence]) -> list[list[Sentence]]:
    parts: list[list[Sentence]] = []
    room = 0
    for _, group in groupby(sentences, key=lambda sentence: sentence.paragraph_index):
        paragraph = list(group)
        words = sum(len(sentence.tokens.all()) for sentence in paragraph)
        if words > room:
            parts.append([])
            room = PART_WORDS
        parts[-1] += paragraph
        room -= words
    return parts


def _languages(story: Story, language: Language) -> dict[str, object]:
    return {
        "learning_language": story.language.name,
        "support_language": language.name,
        "level": story.unit.level.code,
        "notes": prompts.notes(story.language.code, language.code),
    }


def _numbered(sentences: list[Sentence]) -> str:
    return "\n".join(f"[{sentence.index}] {sentence.text}" for sentence in sentences)


def _request(sentences: list[Sentence], lexemes: list[str]) -> dict:
    return {
        "sentences": [
            {
                "index": sentence.index,
                "text": sentence.text,
                "tokens": [
                    {"index": token.index, "text": token.text, "lemma": token.lemma, "pos": token.pos}
                    for token in sentence.tokens.all()
                ],
            }
            for sentence in sentences
        ],
        "lexemes": lexemes,
    }


def _lexemes(sentences: list[Sentence]) -> dict[str, Lexeme]:
    tokens = (token for sentence in sentences for token in sentence.tokens.all())
    return {token.lexeme.key: token.lexeme for token in tokens if token.lexeme}


def _has_gloss(lexeme: Lexeme, language: Language) -> bool:
    return lexeme.glosses.filter(language=language).exists()


# Where an answer does not match the story, in words the model can work with


def explanation_problems(sentences: list[Sentence], lexemes: list[str], answer: Explanation) -> list[str]:
    numbers = [sentence.index for sentence in sentences]
    if [part.index for part in answer.sentences] != numbers:
        return [f"The sentences {numbers[0]}-{numbers[-1]} were asked for; each must be there once, in order."]
    problems = []
    for sentence, part in zip(sentences, answer.sentences, strict=True):
        count = len(sentence.tokens.all())
        if [token.index for token in part.tokens] != list(range(count)):
            problems.append(f"Sentence {sentence.index} has the words 0-{count - 1}; each needs one meaning, in order.")
        problems += _chunk_problems(sentence.index, count, part.chunks)
    if missing := set(lexemes) - {entry.lexeme for entry in answer.lexemes}:
        problems.append(f"These dictionary forms have no general meaning: {', '.join(sorted(missing))}.")
    return problems


def _chunk_problems(number: int, count: int, chunks: list[ChunkAnswer]) -> list[str]:
    problems, free_from = [], 0
    for chunk in chunks:
        if not free_from <= chunk.start < chunk.end < count:
            problems.append(f"Sentence {number}: the chunk {chunk.start}-{chunk.end} is not possible.")
        free_from = chunk.end + 1
    return problems


def question_problems(story: Story, sentences: list[Sentence], answer: Questions) -> list[str]:
    problems = []
    wanted = story.unit.level.question_count
    if len(answer.questions) != wanted:
        problems.append(f"There must be {wanted} questions and not {len(answer.questions)}.")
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
    return problems


# Writing it down


def _forget(story: Story, language: Language) -> None:
    """Remove what an earlier run wrote. Afterwards only what a person corrected is there."""
    produced = {"language": language, "is_edited": False}
    story.texts.filter(**produced).delete()
    SentenceTranslation.objects.filter(sentence__story=story, **produced).delete()
    SentenceNote.objects.filter(sentence__story=story, **produced).delete()
    TokenGloss.objects.filter(token__sentence__story=story, **produced).delete()


def _write_explained(
    sentences: list[Sentence], explained: list[SentenceAnswer], meanings: dict[Lexeme, str], language: Language
) -> None:
    for sentence, part in zip(sentences, explained, strict=True):
        _write_sentence(sentence, part, language)
    LexemeGloss.objects.bulk_create(
        [LexemeGloss(lexeme=lexeme, language=language, gloss=gloss) for lexeme, gloss in meanings.items()]
    )


def _write_sentence(sentence: Sentence, part: SentenceAnswer, language: Language) -> None:
    if not sentence.translations.filter(language=language).exists():
        SentenceTranslation.objects.create(sentence=sentence, language=language, text=part.translation)
    if part.note and not sentence.notes.filter(language=language).exists():
        SentenceNote.objects.create(sentence=sentence, language=language, text=part.note)
    corrected = set(
        TokenGloss.objects.filter(token__sentence=sentence, language=language).values_list("token_id", flat=True)
    )
    TokenGloss.objects.bulk_create(
        [
            TokenGloss(token=token, language=language, gloss=entry.gloss, note=entry.note or "")
            for token, entry in zip(sentence.tokens.all(), part.tokens, strict=True)
            if token.pk not in corrected
        ]
    )
    # The chunks of a sentence belong together: a corrected one keeps the others.
    if not ChunkGloss.objects.filter(chunk__sentence=sentence, is_edited=True).exists():
        _write_chunks(sentence, part.chunks, language)


def _write_chunks(sentence: Sentence, answers: list[ChunkAnswer], language: Language) -> None:
    replace_chunks(
        sentence, [Chunk(start_token=chunk.start, end_token=chunk.end, kind=chunk.kind) for chunk in answers]
    )
    ChunkGloss.objects.bulk_create(
        [
            ChunkGloss(chunk=chunk, language=language, gloss=entry.gloss, note=entry.note or "")
            for chunk, entry in zip(sentence.chunks.all(), answers, strict=True)
        ]
    )


def _write_questions(story: Story, language: Language, answers: list[QuestionAnswer]) -> None:
    """The questions are one test: a corrected one keeps the others."""
    if QuestionText.objects.filter(question__story=story, is_edited=True).exists():
        return
    story.questions.all().delete()
    for index, entry in enumerate(answers):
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


def explaining_language(story: Story) -> Language:
    """The one language in which the stories of this language are explained."""
    languages = support_languages(story.language)
    if len(languages) != 1:
        # Chunks and questions are shared by all readers of a story. The second language needs a step that
        # translates them; writing them twice would erase the texts of the first.
        raise ExplainingLanguageError(story.language, len(languages))
    return languages[0]


def _run(context: Context) -> None:
    story = context.job.story
    annotate_story(story, explaining_language(story), ModelCalls(llm_provider(), context.job, context.beat))


def _inputs(job: Job) -> object:
    """Not the request itself: that one lacks the dictionary words which this step has explained before."""
    story = job.story
    language, level = explaining_language(story), story.unit.level
    sentences = _sentences(story)
    return [
        *(settings.LLM_PROVIDER, settings.LLM_MODEL, settings.LLM_EFFORT),
        *(prompts.text_of("explain_story"), prompts.text_of("ask_questions")),
        *(prompts.notes(story.language.code, language.code), language.code, level.code, level.question_count),
        *(allowed_grammar(story), _request(sentences, sorted(_lexemes(sentences)))),
    ]


def _run_new(context: Context) -> None:
    story = context.job.story
    explain_new_sentences(story, explaining_language(story), ModelCalls(llm_provider(), context.job, context.beat))


def _new_inputs(job: Job) -> object:
    """Once the step is done, no sentence is left here and running it again does nothing."""
    language = explaining_language(job.story)
    return list(job.story.sentences.exclude(translations__language=language).values_list("text", flat=True))


STEP = Step("annotate", _run, _inputs)
NEW_SENTENCES = Step("explain", _run_new, _new_inputs)
