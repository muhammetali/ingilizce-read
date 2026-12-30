"""Providers without a network or a key. The same request always gets the same answer.

The stories come from `samples/`, written by hand; the voice hums one tone for every word.
"""

import json
import math
from array import array
from collections.abc import Callable, Sequence
from functools import cache

from pydantic import BaseModel

from apps.audio.models import Voice
from apps.pipeline.language.tokenize import tokenize
from apps.pipeline.models import LlmCall
from apps.pipeline.samples import Sample, load_samples
from apps.pipeline.sound import to_wav

from .base import LlmResult, LlmUsage, ParsedToken, ProviderRejected, SynthesisResult, WordTime

SAMPLE_RATE = 24_000
WORD_MS = 240
PAUSE_MS = 60
EDGE_MS = 100
_LOUDNESS = 3000  # of 32767
_FADE_MS = 10


class FakeLlm:
    def generate[T: BaseModel](
        self, *, system: str, user: str, schema: type[T], purpose: str, beat: Callable[[], None] = lambda: None
    ) -> LlmResult[T]:
        sample = _sample_in(user)
        # It has nothing better than its first answer when it is asked to repair.
        source = sample.annotation if purpose == LlmCall.Purpose.ANNOTATION else sample.story
        answer = {name: source[name] for name in schema.model_fields}
        usage = LlmUsage(model="fake", text=json.dumps(answer, ensure_ascii=False), stop_reason="end_turn")
        return LlmResult(schema.model_validate(answer), usage)


class FakeParser:
    """Knows the base forms and parts of speech of the samples, and nothing about grammar."""

    def parse(self, texts: Sequence[str], language_code: str) -> list[list[ParsedToken]]:
        known = {text: forms for sample in load_samples() for text, forms in sample.words + sample.question_words}
        if unknown := set(texts) - known.keys():
            raise ProviderRejected(f"The fake parser knows the sentences of the samples only: {min(unknown)!r}")
        return [
            [
                ParsedToken(token.start, token.end, token.text, lemma, pos)
                for token, (lemma, pos) in zip(tokenize(text, language_code), known[text], strict=True)
            ]
            for text in texts
        ]


class FakeTts:
    def synthesize(self, text: str, words: Sequence[str], voice: Voice) -> SynthesisResult:
        if not words:
            raise ProviderRejected("There is no word to speak.")
        starts = [EDGE_MS + index * (WORD_MS + PAUSE_MS) for index in range(len(words))]
        silence = array("h", bytes(2 * _samples(PAUSE_MS)))
        edge = array("h", bytes(2 * _samples(EDGE_MS)))
        sound = edge[:]
        for _ in words:
            sound += _tone(voice.provider_voice) + silence
        sound += edge
        return SynthesisResult(
            to_wav(sound.tobytes(), SAMPLE_RATE), [WordTime(start, start + WORD_MS) for start in starts]
        )

    def pronunciation(self, word: str, voice: Voice) -> str:
        return word.lower()

    def record_word(self, pronunciation: str, voice: Voice) -> bytes:
        return self.synthesize(pronunciation, [pronunciation], voice).wav


def _sample_in(request: str) -> Sample:
    """The sample the request is about: it names the note on the story or holds its text."""
    for sample in load_samples():
        if any(json.dumps(text, ensure_ascii=False)[1:-1] in request for text in (sample.brief, sample.words[0][0])):
            return sample
    raise ProviderRejected("The fake model knows the stories of the samples only.")


def _samples(milliseconds: int) -> int:
    return milliseconds * SAMPLE_RATE // 1000


@cache
def _tone(name: str) -> array:
    """The hum of a voice: every voice has its own pitch, without a click at its ends."""
    pitch = 220 + 40 * (sum(name.encode()) % 6)
    count, fade = _samples(WORD_MS), _samples(_FADE_MS)
    return array(
        "h",
        (
            round(_LOUDNESS * min(1, i / fade, (count - i) / fade) * math.sin(2 * math.pi * pitch * i / SAMPLE_RATE))
            for i in range(count)
        ),
    )
