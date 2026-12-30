import json

import pytest

from apps.audio.models import Voice
from apps.audio.services import seed_voices
from apps.curriculum.services import seed_curriculum

from .factories import make_voice

pytestmark = pytest.mark.django_db


def test_the_voices_are_added_once_and_the_panel_has_the_last_word():
    seed_curriculum()
    assert seed_voices() == 2
    assert Voice.objects.filter(is_active=True, provider=Voice.Provider.KOKORO).count() == 2
    default = Voice.objects.get(is_default=True)
    Voice.objects.filter(pk=default.pk).update(rate="0.95")
    assert seed_voices() == 0
    default.refresh_from_db()
    assert str(default.rate) == "0.95"


def test_a_language_keeps_the_default_voice_it_has(tmp_path):
    present = make_voice(is_default=True)
    entry = {"code": "new", "language": present.language.code, "display_name": "New", "accent": "x", "gender": "male"}
    entry |= {"provider": "fake", "provider_voice": "hum", "rate": "1.00", "is_default": True}
    file = tmp_path / "voices.json"
    file.write_text(json.dumps([entry]))
    assert seed_voices(file) == 1
    assert Voice.objects.get(is_default=True) == present
