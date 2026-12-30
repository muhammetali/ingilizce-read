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
from apps.pipeline.answers import Explanation, Questions
from apps.pipeline.language.tokenize import tokenize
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
        if schema is Explanation:
            source = _explanation(sample, user)
        else:
            source = sample.annotation if schema is Questions else sample.story
        answer = {name: source[name] for name in schema.model_fields}
        usage = LlmUsage(model="fake", text=json.dumps(answer, ensure_ascii=False), stop_reason="end_turn")
        return LlmResult(schema.model_validate(answer), usage)


class FakeParser:
    """Knows the words of the samples with their base form and part of speech, and nothing about grammar."""

    def parse(self, texts: Sequence[str], language_code: str) -> list[list[ParsedToken]]:
        sentences = {text: forms for sample in load_samples() for text, forms in sample.words + sample.question_words}
        words = {
            token.text.lower(): form
            for text, forms in sentences.items()
            for token, form in zip(tokenize(text, language_code), forms, strict=True)
        }
        answer = []
        for text in texts:
            tokens = tokenize(text, language_code)
            forms = sentences.get(text) or [words.get(token.text.lower()) for token in tokens]
            if None in forms:
                raise ProviderRejected(f"The fake parser knows the words of the samples only: {text!r}")
            answer.append(
                [
                    ParsedToken(token.start, token.end, token.text, lemma, pos)
                    for token, (lemma, pos) in zip(tokens, forms, strict=True)
                ]
            )
        return answer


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


def _explanation(sample: Sample, request: str) -> dict:
    """Of the sentences that are asked for. One that the sample does not have gets its own words as an answer."""
    asked, _ = json.JSONDecoder().raw_decode(request, request.index('{"sentences":'))
    known = {text: entry for (text, _), entry in zip(sample.words, sample.annotation["sentences"], strict=True)}
    sentences = [
        known[sentence["text"]] | {"index": sentence["index"]}
        if sentence["text"] in known
        else {
            "index": sentence["index"],
            "translation": sentence["text"],
            "tokens": [{"index": token["index"], "gloss": token["text"]} for token in sentence["tokens"]],
        }
        for sentence in asked["sentences"]
    ]
    glosses = {entry["lexeme"]: entry["gloss"] for entry in sample.annotation["lexemes"]}
    lexemes = [{"lexeme": key, "gloss": glosses.get(key, key.partition("|")[0])} for key in asked["lexemes"]]
    return {"sentences": sentences, "lexemes": lexemes}


def _sample_in(request: str) -> Sample:
    """The sample the request is about: it names the note on the story or holds a sentence of it."""
    for sample in load_samples():
        texts = (sample.brief, *(text for text, _ in sample.words))
        if any(json.dumps(text, ensure_ascii=False)[1:-1] in request for text in texts):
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
