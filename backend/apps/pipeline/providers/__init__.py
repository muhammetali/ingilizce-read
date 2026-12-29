"""The outside services behind the production line. Which one works is a setting; nothing else knows it."""

from django.conf import settings

from .base import LlmProvider, ProviderMisconfigured, TtsProvider, WordAnalyzer


def llm_provider() -> LlmProvider:
    if settings.LLM_PROVIDER == "fake":
        from .fake import FakeLlm

        return FakeLlm()
    raise ProviderMisconfigured(f"LLM_PROVIDER={settings.LLM_PROVIDER} is not built yet.")


def tts_provider() -> TtsProvider:
    if settings.TTS_PROVIDER == "fake":
        from .fake import FakeTts

        return FakeTts()
    raise ProviderMisconfigured(f"TTS_PROVIDER={settings.TTS_PROVIDER} is not built yet.")


def word_analyzer() -> WordAnalyzer:
    if settings.LLM_PROVIDER == "fake":
        from .fake import FakeAnalyzer

        return FakeAnalyzer()
    raise ProviderMisconfigured("The word analyzer for written stories is not built yet.")
