"""The outside services behind the production line. Which one works is a setting, or a value of the voice; nothing else
knows it."""

from django.conf import settings

from apps.audio.models import Voice

from .base import LlmProvider, Parser, ProviderMisconfigured, TtsProvider


def llm_provider() -> LlmProvider:
    if settings.LLM_PROVIDER == "fake":
        from .fake import FakeLlm

        return FakeLlm()
    if settings.LLM_PROVIDER == "manual":
        from .manual import ManualLlm

        return ManualLlm()
    try:
        from .anthropic_llm import AnthropicLlm
    except ImportError as error:
        raise ProviderMisconfigured("Only the image of the worker has the client of the Claude API.") from error

    return AnthropicLlm()


def tts_provider(voice: Voice) -> TtsProvider:
    """Every voice says itself who speaks it."""
    if voice.provider == Voice.Provider.FAKE:
        from .fake import FakeTts

        return FakeTts()
    try:
        from .kokoro import KokoroTts
    except ImportError as error:
        raise ProviderMisconfigured("Only the image of the worker has Kokoro.") from error

    return KokoroTts()


def parser() -> Parser:
    if settings.PARSER_PROVIDER == "fake":
        from .fake import FakeParser

        return FakeParser()
    try:
        from .spacy_parser import SpacyParser
    except ImportError as error:
        raise ProviderMisconfigured("Only the image of the worker has spaCy.") from error

    return SpacyParser()
