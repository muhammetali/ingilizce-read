"""The outside services behind the production line. Which one works is a setting; nothing else knows it."""

from django.conf import settings

from .base import LlmProvider, Parser, ProviderMisconfigured, TtsProvider


def llm_provider() -> LlmProvider:
    if settings.LLM_PROVIDER == "fake":
        from .fake import FakeLlm

        return FakeLlm()
    try:
        from .anthropic_llm import AnthropicLlm
    except ImportError as error:
        raise ProviderMisconfigured("Only the image of the worker has the client of the Claude API.") from error

    return AnthropicLlm()


def tts_provider() -> TtsProvider:
    if settings.TTS_PROVIDER == "fake":
        from .fake import FakeTts

        return FakeTts()
    raise ProviderMisconfigured(f"TTS_PROVIDER={settings.TTS_PROVIDER} is not built yet.")


def parser() -> Parser:
    if settings.PARSER_PROVIDER == "fake":
        from .fake import FakeParser

        return FakeParser()
    try:
        from .spacy_parser import SpacyParser
    except ImportError as error:
        raise ProviderMisconfigured("Only the image of the worker has spaCy.") from error

    return SpacyParser()
