"""Builds the files of one story from the database. Nothing here writes a file or a record."""

from collections.abc import Iterable, Sequence
from dataclasses import dataclass

from django.db.models import Prefetch, QuerySet
from pydantic import ValidationError as SchemaError

from apps.assessment.models import Question, QuestionText
from apps.assessment.word_questions import word_questions
from apps.audio.models import Narration, Voice
from apps.content.models import (
    Chunk,
    ChunkGloss,
    Sentence,
    SentenceNote,
    SentenceTranslation,
    Story,
    StoryText,
    Token,
    TokenGloss,
)
from apps.curriculum.models import Language, Lexeme, LexemeGloss

from . import schemas
from .files import PublishedFile, canonical_json, short, sound_file, story_file


class PackageError(Exception):
    """The story cannot be published as it is. The message is for the panel."""


@dataclass(frozen=True)
class NarrationPackage:
    voice: Voice
    timings: schemas.Timings
    words: schemas.WordClips
    audio_file: PublishedFile
    timings_file: PublishedFile
    words_audio_file: PublishedFile
    words_file: PublishedFile

    @property
    def files(self) -> list[PublishedFile]:
        return [self.audio_file, self.timings_file, self.words_audio_file, self.words_file]


@dataclass(frozen=True)
class StoryPackage:
    story: Story
    base: schemas.BaseLayer
    support: schemas.SupportLayer
    base_file: PublishedFile
    support_file: PublishedFile
    narrations: list[NarrationPackage]
    new_lexemes: list[str]

    @property
    def files(self) -> list[PublishedFile]:
        return [self.base_file, self.support_file, *(file for part in self.narrations for file in part.files)]


def build_story(story: Story, language: Language, voices: Sequence[Voice]) -> StoryPackage:
    """The files of a story for readers of `language`, spoken by every one of `voices`."""
    story = _with_everything(story, language)
    try:
        base = _base(story)
        base_file = story_file(story.public_id, "base", canonical_json(base))
        base_hash = short(base_file.ref.sha256)
        support = _support(story, language, base_hash)
        narrations = [_narration(story, voice, base_hash) for voice in voices]
        for narration in narrations:
            check_layers(base, support, narration.timings, narration.words)
    except SchemaError as error:
        first = error.errors()[0]
        raise PackageError(f"Paket kurallarına uymuyor: {error.title}, {first['loc']}: {first['msg']}") from error
    support_file = story_file(story.public_id, f"support-{language.code}", canonical_json(support))
    return StoryPackage(story, base, support, base_file, support_file, narrations, _new_lexemes(story))


def check_layers(
    base: schemas.BaseLayer, support: schemas.SupportLayer, timings: schemas.Timings, words: schemas.WordClips
) -> None:
    """The four layers of a story speak about the same sentences, words, chunks and questions."""
    token_counts = [len(sentence.tokens) for sentence in base.sentences]
    checks = {
        "destek katmanının kelimeleri": [len(sentence.tokens) for sentence in support.sentences] == token_counts,
        "zamanların kelimeleri": [len(sentence.tokens) for sentence in timings.sentences] == token_counts,
        "kelime seslerinin kelimeleri": [len(sentence) for sentence in words.sentences] == token_counts,
        "destek katmanının öbekleri": [len(sentence.chunks) for sentence in support.sentences]
        == [len(sentence.chunks) for sentence in base.sentences],
        "destek katmanının soruları": [len(question.options) for question in support.questions]
        == [len(question.options) for question in base.questions],
        "destek katmanının sözcükleri": support.lexemes.keys() == base.lexemes.keys(),
        "kelime sorularının kelimeleri": all(
            item.sentence_index < len(token_counts) and item.token_index < token_counts[item.sentence_index]
            for item in support.vocab_items
        ),
        "hikâye kimliği": len({layer.story_id for layer in (base, support, timings, words)}) == 1,
        "temel katman özeti": len({layer.base_hash for layer in (support, timings, words)}) == 1,
    }
    if broken := [name for name, agrees in checks.items() if not agrees]:
        raise PackageError(f"Hikâyenin dosyaları birbirini tutmuyor: {', '.join(broken)}.")


def _with_everything(story: Story, language: Language) -> Story:
    """The story with all a package needs, in a fixed number of queries. `support` holds the one text in `language`."""

    def support(name: str, texts: QuerySet) -> Prefetch:
        return Prefetch(name, texts.filter(language=language), to_attr="support")

    tokens = Token.objects.select_related("lexeme__level").prefetch_related(
        support("glosses", TokenGloss.objects),
        support("lexeme__glosses", LexemeGloss.objects),
    )
    sentences = Sentence.objects.prefetch_related(
        Prefetch("tokens", tokens),
        Prefetch("chunks", Chunk.objects.prefetch_related(support("glosses", ChunkGloss.objects))),
        support("translations", SentenceTranslation.objects),
        Prefetch("notes", SentenceNote.objects.filter(language=language), to_attr="support_notes"),
    )
    return (
        Story.objects.select_related("unit__level__language")
        .prefetch_related(
            support("texts", StoryText.objects),
            Prefetch("sentences", sentences),
            Prefetch("questions", Question.objects.prefetch_related(support("texts", QuestionText.objects))),
            Prefetch("narrations", Narration.objects.select_related("voice")),
            "target_lexemes",
        )
        .get(pk=story.pk)
    )


def _base(story: Story) -> schemas.BaseLayer:
    sentences = list(story.sentences.all())
    if not sentences:
        raise PackageError("Hikâyenin metni yok.")
    paragraphs: list[list[int]] = [[] for _ in range(sentences[-1].paragraph_index + 1)]
    for sentence in sentences:
        paragraphs[sentence.paragraph_index].append(sentence.index)
    return schemas.BaseLayer(
        story_id=story.public_id,
        language=story.language.code,
        level=story.unit.level.code,
        title=story.title,
        paragraphs=paragraphs,
        sentences=[
            schemas.BaseSentence(
                index=sentence.index,
                text=sentence.text,
                tokens=[
                    schemas.BaseToken(
                        index=token.index,
                        start=token.start,
                        end=token.end,
                        lemma=token.lemma,
                        pos=token.pos,
                        lexeme=token.lexeme.key if token.lexeme else None,
                    )
                    for token in sentence.tokens.all()
                ],
                chunks=[
                    schemas.BaseChunk(
                        index=chunk.index, start_token=chunk.start_token, end_token=chunk.end_token, kind=chunk.kind
                    )
                    for chunk in sentence.chunks.all()
                ],
            )
            for sentence in sentences
        ],
        questions=[
            schemas.BaseQuestion(
                index=question.index,
                kind=question.kind,
                prompt=question.prompt,
                options=question.options,
                answer=question.answer,
                evidence_sentence=question.evidence_sentence,
            )
            for question in story.questions.all()
        ],
        lexemes={
            lexeme.key: schemas.BaseLexeme(
                lemma=lexeme.lemma, pos=lexeme.pos, level=lexeme.level.code if lexeme.level else None
            )
            for lexeme in _lexemes(story)
        },
    )


def _support(story: Story, language: Language, base_hash: str) -> schemas.SupportLayer:
    sentences = story.sentences.all()
    tokens = [token for sentence in sentences for token in sentence.tokens.all()]
    chunks = [chunk for sentence in sentences for chunk in sentence.chunks.all()]
    missing = {
        "hikâye başlığı": _without_support([story]),
        "cümle çevirisi": _without_support(sentences),
        "kelime anlamı": _without_support(tokens),
        "öbek anlamı": _without_support(chunks),
        "soru metni": _without_support(story.questions.all()),
        "sözcük anlamı": _without_support(_lexemes(story)),
    }
    if any(missing.values()):
        parts = ", ".join(f"{count} {name}" for name, count in missing.items() if count)
        raise PackageError(f"{language.name} için eksik: {parts}.")
    return schemas.SupportLayer(
        story_id=story.public_id,
        language=language.code,
        base_hash=base_hash,
        title=story.support[0].title,
        sentences=[
            schemas.SupportSentence(
                index=sentence.index,
                translation=sentence.support[0].text,
                note=sentence.support_notes[0].text if sentence.support_notes else None,
                tokens=[_gloss(schemas.SupportToken, token) for token in sentence.tokens.all()],
                chunks=[_gloss(schemas.SupportChunk, chunk) for chunk in sentence.chunks.all()],
            )
            for sentence in sentences
        ],
        questions=[
            schemas.SupportQuestion(
                index=question.index,
                prompt=question.support[0].prompt,
                options=question.support[0].options,
                explanation=question.support[0].explanation,
            )
            for question in story.questions.all()
        ],
        vocab_items=[
            schemas.SupportVocabItem(
                index=index,
                sentence_index=question.token.sentence.index,
                token_index=question.token.index,
                options=question.options,
                answer=question.answer,
            )
            for index, question in enumerate(word_questions(story, language))
        ],
        lexemes={lexeme.key: schemas.SupportLexeme(gloss=lexeme.support[0].gloss) for lexeme in _lexemes(story)},
    )


def _narration(story: Story, voice: Voice, base_hash: str) -> NarrationPackage:
    narration = next((item for item in story.narrations.all() if item.voice_id == voice.pk), None)
    if narration is None:
        raise PackageError(f"{voice} sesi eksik.")

    def sound(name: str, file) -> tuple[PublishedFile, str]:
        try:
            found = sound_file(story.public_id, f"{name}-{voice.code}", lambda: file.storage.open(file.name, "rb"))
        except FileNotFoundError as error:
            raise PackageError(f"{voice} sesinin dosyası bulunamadı: {file.name}") from error
        except ValueError as error:
            raise PackageError(f"{voice} sesinin dosyası boş: {file.name}") from error
        return found, short(found.ref.sha256)

    audio_file, audio_hash = sound("audio", narration.file)
    words_audio_file, words_audio_hash = sound("words", narration.words_file)
    shared = {"story_id": story.public_id, "voice": voice.code, "base_hash": base_hash}
    timings = schemas.Timings(
        **shared, audio_hash=audio_hash, duration_ms=narration.duration_ms, sentences=narration.timings
    )
    words = schemas.WordClips(**shared, audio_hash=words_audio_hash, **narration.words)
    return NarrationPackage(
        voice=voice,
        timings=timings,
        words=words,
        audio_file=audio_file,
        timings_file=story_file(story.public_id, f"timings-{voice.code}", canonical_json(timings)),
        words_audio_file=words_audio_file,
        words_file=story_file(story.public_id, f"words-{voice.code}", canonical_json(words)),
    )


def _lexemes(story: Story) -> list[Lexeme]:
    """The words of the story's language it uses, each once, in the order they appear."""
    tokens = (token for sentence in story.sentences.all() for token in sentence.tokens.all())
    return list({token.lexeme.key: token.lexeme for token in tokens if token.lexeme}.values())


def _new_lexemes(story: Story) -> list[str]:
    """What the reader may not know yet: the words the story teaches and those above its level."""
    taught = {lexeme.key for lexeme in story.target_lexemes.all()}
    order = story.unit.level.order
    return [
        lexeme.key
        for lexeme in _lexemes(story)
        if lexeme.key in taught or (lexeme.level is not None and lexeme.level.order > order)
    ]


def _without_support(records: Iterable) -> int:
    return sum(1 for record in records if not record.support)


def _gloss[T: schemas.Part](schema: type[T], record: Token | Chunk) -> T:
    text = record.support[0]
    return schema(index=record.index, gloss=text.gloss, note=text.note or None)
