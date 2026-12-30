"""What the production line asks of a provider, in words of its own."""

from collections.abc import Callable, Mapping, Sequence
from dataclasses import dataclass
from types import MappingProxyType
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
class LlmUsage:
    """What a call to a language model said and cost, also when its answer is of no use."""

    model: str = ""
    """The model that really answered."""
    text: str = ""
    input_tokens: int = 0
    output_tokens: int = 0
    cache_read_tokens: int = 0
    stop_reason: str = ""


@dataclass(frozen=True)
class LlmResult[T: BaseModel]:
    parsed: T
    usage: LlmUsage = LlmUsage()


class LlmRefused(ProviderRejected):
    """The model does not answer this request, or not to its end."""

    def __init__(self, message: str, usage: LlmUsage) -> None:
        super().__init__(message)
        self.usage = usage


class LlmAnswerInvalid(ProviderError):
    """The answer does not have the form that was asked for. The next one may."""

    panel_text = "Modelin yanıtı istenen biçimde değil."

    def __init__(self, message: str, usage: LlmUsage) -> None:
        super().__init__(message)
        self.usage = usage


class LlmProvider(Protocol):
    def generate[T: BaseModel](
        self, *, system: str, user: str, schema: type[T], purpose: str, beat: Callable[[], None] = lambda: None
    ) -> LlmResult[T]:
        """An answer in the form of `schema`. `purpose` is one of `LlmCall.Purpose`.

        `beat` is called again and again while the answer comes in; what it raises ends the call.
        """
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


class ParsedToken(NamedTuple):
    """A piece of a sentence as the parser cuts it, which is not always one of our words: "don't" has two."""

    start: int
    end: int
    text: str
    lemma: str
    pos: str
    """A universal part-of-speech tag."""
    tag: str = ""
    """The finer tag of the language, such as VBD."""
    dep: str = ""
    """How it hangs on its head."""
    head: int = -1
    """The place of its head in the list."""
    features: Mapping[str, str] = MappingProxyType({})
    """Tense, degree and the like, by their universal names."""


class Parser(Protocol):
    def parse(self, texts: Sequence[str], language_code: str) -> list[list[ParsedToken]]:
        """The pieces of every sentence, in reading order."""
        ...
