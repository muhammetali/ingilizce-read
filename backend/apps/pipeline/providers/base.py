"""What the production line asks of a provider, in words of its own."""

from collections.abc import Sequence
from dataclasses import dataclass
from typing import NamedTuple, Protocol

from pydantic import BaseModel

from apps.audio.models import Voice
from apps.pipeline.errors import ProductionError


class ProviderError(ProductionError):
    """A provider did not do its work."""


class ProviderUnavailable(ProviderError):
    """Not now; the same request may work later."""

    panel_text = "Dış hizmet yanıt vermedi."


class ProviderRejected(ProviderError):
    """Not this request; asking again does not help."""

    panel_text = "Dış hizmet isteği geri çevirdi."
    try_again = False


class ProviderMisconfigured(ProviderError):
    """The settings do not name a provider that works."""

    panel_text = "Dış hizmetin ayarı eksik ya da yanlış."
    try_again = False


@dataclass(frozen=True)
class LlmResult[T: BaseModel]:
    parsed: T
    input_tokens: int = 0
    output_tokens: int = 0
    cache_read_tokens: int = 0
    stop_reason: str = ""


class LlmProvider(Protocol):
    def generate[T: BaseModel](self, *, system: str, user: str, schema: type[T], purpose: str) -> LlmResult[T]:
        """An answer in the form of `schema`. `purpose` is one of `LlmCall.Purpose`."""
        ...


class EngineWord(NamedTuple):
    text: str
    start_ms: int
    end_ms: int


@dataclass(frozen=True)
class SynthesisResult:
    wav: bytes
    """One channel, 16 bits."""
    words: list[EngineWord]


class TtsProvider(Protocol):
    def synthesize(self, text: str, voice: Voice) -> SynthesisResult: ...


class WordForm(NamedTuple):
    lemma: str
    pos: str


class WordAnalyzer(Protocol):
    def analyze(self, sentence: str, words: Sequence[str]) -> list[WordForm]:
        """The base form and the part of speech of every word."""
        ...
