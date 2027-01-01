"""The published files, as models. The only description of them: the app's classes are generated from it.

Each model refuses contents that contradict themselves; `packages.check_layers` compares the files of a story.
Adding a field keeps the schema number. Removing one or changing its meaning raises it.
"""

from collections.abc import Sequence
from datetime import datetime
from itertools import chain, pairwise
from typing import Annotated, Literal, Self
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, model_validator

from apps.assessment.models import Question
from apps.audio.models import Voice
from apps.content.models import Chunk
from apps.curriculum.models import PartOfSpeech

SCHEMA_VERSION = 1

POINTER_PATH = "v1/courses/{course}/current.json"
"""The one address that the app has to know; it finds every other file from there."""

Index = Annotated[int, Field(ge=0)]
Milliseconds = Annotated[int, Field(ge=0)]
Text = Annotated[str, Field(min_length=1)]
ShortHash = Annotated[str, Field(pattern=r"^[0-9a-f]{16}$", description="The first 16 digits of a SHA-256.")]


def _allow_new_fields(schema: dict) -> None:
    schema.pop("additionalProperties", None)


class Part(BaseModel):
    """Our own code may not write an unknown field; the app ignores one, so the contract does not forbid it."""

    model_config = ConfigDict(extra="forbid", json_schema_extra=_allow_new_fields)


class Document(Part):
    """A whole file."""

    model_config = ConfigDict(
        validate_by_name=True,
        validate_by_alias=True,
        serialize_by_alias=True,
        json_schema_serialization_defaults_required=True,
    )

    schema_version: int = Field(SCHEMA_VERSION, alias="schema", ge=1)


def _numbered(name: str, items: Sequence) -> None:
    if [item.index for item in items] != list(range(len(items))):
        raise ValueError(f"The {name} are not numbered 0, 1, 2...")


def _ascending(name: str, spans: Sequence[Sequence[int]], gap: int = 0) -> None:
    """Each span has a length and starts at least `gap` after the end of the one before it."""
    if any(end <= start for start, end in spans) or any(a[1] + gap > b[0] for a, b in pairwise(spans)):
        raise ValueError(f"The {name} are empty, overlap or are out of order.")


# The base layer: the story in its own language.


class BaseToken(Part):
    index: Index
    start: Index
    end: Index
    lemma: Text
    pos: Literal[*PartOfSpeech.values]
    lexeme: str | None = Field(description="A key of `lexemes`; null for names and for numbers in digits.")


class BaseChunk(Part):
    index: Index
    start_token: Index
    end_token: Index = Field(description="This word belongs to the chunk.")
    kind: Literal[*Chunk.Kind.values]


class BaseSentence(Part):
    index: Index
    text: Text
    tokens: list[BaseToken] = Field(min_length=1)
    chunks: list[BaseChunk]

    @model_validator(mode="after")
    def _check(self) -> Self:
        _numbered("words", self.tokens)
        _numbered("chunks", self.chunks)
        _ascending("words", [(token.start, token.end) for token in self.tokens])
        _ascending("chunks", [(chunk.start_token, chunk.end_token + 1) for chunk in self.chunks])
        if self.tokens[-1].end > len(self.text):
            raise ValueError("A word ends after its sentence.")
        if self.chunks and self.chunks[-1].end_token >= len(self.tokens):
            raise ValueError("A chunk ends after its sentence.")
        return self


class BaseQuestion(Part):
    index: Index
    kind: Literal[*Question.Kind.values]
    prompt: Text
    options: list[Text] = Field(min_length=2)
    answer: Index
    evidence_sentence: Index

    @model_validator(mode="after")
    def _check(self) -> Self:
        if self.answer >= len(self.options):
            raise ValueError("The answer is not one of the options.")
        return self


class BaseLexeme(Part):
    lemma: Text
    pos: Literal[*PartOfSpeech.values]
    level: str | None = Field(description="Null when no word list has the word.")


class BaseLayer(Document):
    story_id: UUID
    language: Text
    level: Text
    title: Text
    paragraphs: list[Annotated[list[Index], Field(min_length=1)]]
    sentences: list[BaseSentence] = Field(min_length=1)
    questions: list[BaseQuestion]
    lexemes: dict[str, BaseLexeme]

    @model_validator(mode="after")
    def _check(self) -> Self:
        _numbered("sentences", self.sentences)
        _numbered("questions", self.questions)
        if list(chain(*self.paragraphs)) != list(range(len(self.sentences))):
            raise ValueError("The paragraphs do not hold every sentence once and in order.")
        if any(question.evidence_sentence >= len(self.sentences) for question in self.questions):
            raise ValueError("A question rests on a sentence that does not exist.")
        used = {token.lexeme for sentence in self.sentences for token in sentence.tokens} - {None}
        if used != self.lexemes.keys():
            raise ValueError("The lexemes are not the ones the words use.")
        return self


# The support layer: the same story explained in the reader's language.


class SupportToken(Part):
    index: Index
    gloss: Text
    note: str | None


class SupportChunk(Part):
    index: Index
    gloss: Text
    note: str | None


class SupportSentence(Part):
    index: Index
    translation: Text
    note: str | None
    tokens: list[SupportToken]
    chunks: list[SupportChunk]

    @model_validator(mode="after")
    def _check(self) -> Self:
        _numbered("words", self.tokens)
        _numbered("chunks", self.chunks)
        return self


class SupportQuestion(Part):
    index: Index
    prompt: Text
    options: list[Text]
    explanation: Text


class SupportVocabItem(Part):
    index: Index
    sentence_index: Index
    token_index: Index
    options: list[Text] = Field(min_length=2)
    answer: Index

    @model_validator(mode="after")
    def _check(self) -> Self:
        if self.answer >= len(self.options):
            raise ValueError("The answer is not one of the options.")
        return self


class SupportLexeme(Part):
    gloss: Text


class SupportLayer(Document):
    story_id: UUID
    language: Text
    base_hash: ShortHash
    title: Text
    sentences: list[SupportSentence]
    questions: list[SupportQuestion]
    vocab_items: list[SupportVocabItem]
    lexemes: dict[str, SupportLexeme]

    @model_validator(mode="after")
    def _check(self) -> Self:
        _numbered("sentences", self.sentences)
        _numbered("questions", self.questions)
        _numbered("word questions", self.vocab_items)
        return self


# The sound layers, one pair per voice.


class SentenceTimings(Part):
    index: Index
    start_ms: Milliseconds
    end_ms: Milliseconds
    tokens: list[Annotated[list[Index], Field(min_length=3, max_length=3)]] = Field(
        min_length=1, description="[word, start_ms, end_ms] for every word."
    )

    @model_validator(mode="after")
    def _check(self) -> Self:
        if [token[0] for token in self.tokens] != list(range(len(self.tokens))):
            raise ValueError("The words are not numbered 0, 1, 2...")
        _ascending("word times", [token[1:] for token in self.tokens])
        if (self.start_ms, self.end_ms) != (self.tokens[0][1], self.tokens[-1][2]):
            raise ValueError("The sentence does not start with its first word and end with its last.")
        return self


class Timings(Document):
    """When each word is spoken, from the start of the story's sound."""

    story_id: UUID
    voice: Text
    base_hash: ShortHash
    audio_hash: ShortHash
    duration_ms: Milliseconds
    sentences: list[SentenceTimings] = Field(min_length=1)

    @model_validator(mode="after")
    def _check(self) -> Self:
        _numbered("sentences", self.sentences)
        _ascending("sentence times", [(sentence.start_ms, sentence.end_ms) for sentence in self.sentences])
        if self.sentences[-1].end_ms > self.duration_ms:
            raise ValueError("The last word ends after the sound.")
        return self


class WordClips(Document):
    """Where the recording of each single word is in the file of word sounds."""

    story_id: UUID
    voice: Text
    base_hash: ShortHash
    audio_hash: ShortHash
    duration_ms: Milliseconds
    clips: list[Annotated[list[Index], Field(min_length=2, max_length=2)]] = Field(
        min_length=1, description="[start_ms, end_ms] of every recording."
    )
    sentences: list[list[Index]] = Field(description="The recording of every word of every sentence.")

    @model_validator(mode="after")
    def _check(self) -> Self:
        _ascending("recordings", self.clips, gap=1)
        if self.clips[-1][1] > self.duration_ms:
            raise ValueError("The last recording ends after the sound.")
        if set(chain(*self.sentences)) != set(range(len(self.clips))):
            raise ValueError("The words do not use every recording, or use one that does not exist.")
        return self


# The catalog: what the library shows, and where the files are.


class FileRef(Part):
    path: Text = Field(description="From the root of the published files.")
    sha256: Annotated[str, Field(pattern=r"^[0-9a-f]{64}$")]
    bytes: Annotated[int, Field(gt=0)]


class NarrationFiles(Part):
    duration_ms: Milliseconds
    audio: FileRef
    timings: FileRef
    words_audio: FileRef
    words: FileRef


class StoryFiles(Part):
    base: FileRef
    support: FileRef
    narrations: dict[str, NarrationFiles] = Field(min_length=1, description="By the code of the voice.")


class CatalogVoice(Part):
    code: Text
    name: Text
    accent: Text
    gender: Literal[*Voice.Gender.values]
    is_default: bool


class CatalogLevel(Part):
    code: Text
    order: int
    title: Text
    description: Text
    sample: Text


class CatalogUnit(Part):
    id: UUID
    level: Text
    order: int
    title: Text
    title_support: Text
    summary: Text
    stories: list[UUID] = Field(min_length=1)


class CatalogStory(Part):
    id: UUID
    unit: UUID
    order: int
    level: Text
    title: Text
    title_support: Text
    word_count: Annotated[int, Field(gt=0)]
    sentence_count: Annotated[int, Field(gt=0)]
    new_lexemes: list[str]
    files: StoryFiles


class CatalogManifest(Document):
    course: Text
    version: Annotated[int, Field(ge=1)]
    generated_at: datetime
    learning_language: Text
    support_language: Text
    voices: list[CatalogVoice] = Field(min_length=1)
    levels: list[CatalogLevel] = Field(min_length=1)
    units: list[CatalogUnit] = Field(min_length=1)
    stories: list[CatalogStory] = Field(min_length=1)

    @model_validator(mode="after")
    def _check(self) -> Self:
        if [(unit.id, story) for unit in self.units for story in unit.stories] != [
            (story.unit, story.id) for story in self.stories
        ]:
            raise ValueError("The units and the stories do not list the same stories in the same order.")
        if len({story.id for story in self.stories}) != len(self.stories):
            raise ValueError("A story is listed twice.")
        if not {part.level for part in (*self.units, *self.stories)} <= {level.code for level in self.levels}:
            raise ValueError("A level is missing.")
        voices = {voice.code for voice in self.voices}
        if any(not story.files.narrations.keys() <= voices for story in self.stories):
            raise ValueError("A voice is missing.")
        return self


class CatalogPointer(Document):
    """`current.json`: the only file that says which catalog is in use."""

    course: Text
    version: Annotated[int, Field(ge=1)]
    manifest: FileRef


class CourseEntry(Part):
    code: Text
    learning_language: Text
    support_language: Text
    title: Text
    current: Text = Field(description="The path of the course's `current.json`.")


class CourseIndex(Document):
    courses: list[CourseEntry]
