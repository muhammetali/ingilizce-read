from pathlib import Path

import pytest
from django.db import IntegrityError, transaction

from apps.audio.models import SentenceAudio, WordRecording
from apps.audio.selectors import required_voices, silent_sentence_count
from apps.content.tests.factories import make_story

from .factories import make_sentence_audio, make_voice

pytestmark = pytest.mark.django_db


def refuses(create, constraint):
    with pytest.raises(IntegrityError, match=constraint), transaction.atomic():
        create()


def test_a_language_has_one_default_voice():
    voice = make_voice(is_default=True)
    refuses(lambda: make_voice(language=voice.language, is_default=True), "voice_one_default")
    make_voice(language=voice.language)
    make_voice(is_default=True)  # another language has its own


def test_a_voice_that_is_switched_off_cannot_be_the_default():
    refuses(lambda: make_voice(is_default=True, is_active=False), "voice_default_is_active")


def test_a_sentence_has_one_sound_per_voice():
    sentence, voice = make_story("The bus stops.").sentences.get(), make_voice()
    make_sentence_audio(sentence, voice)
    refuses(lambda: make_sentence_audio(sentence, voice), "sentence_audio_voice")


def test_words_that_sound_the_same_share_one_recording_per_voice():
    values = {"pronunciation": "bˈʌs", "input_hash": "0" * 64, "file": "words/bus.wav", "duration_ms": 500}
    voice = make_voice()
    WordRecording.objects.create(voice=voice, **values)
    refuses(lambda: WordRecording.objects.create(voice=voice, **values), "word_recording_pronunciation")
    WordRecording.objects.create(voice=make_voice(), **values)


def test_a_story_needs_every_active_voice_of_its_language():
    story = make_story("The bus stops.", "Deniz gets on.")
    first = make_voice(language=story.language)
    make_voice(language=story.language, is_active=False)
    make_voice()
    assert required_voices(story) == [first]
    assert silent_sentence_count(story, first) == 2
    make_sentence_audio(story.sentences.first(), first)
    assert silent_sentence_count(story, first) == 1


def test_sounds_are_kept_in_the_working_folder(settings):
    folder = Path(SentenceAudio._meta.get_field("file").storage.location)
    assert folder == Path(settings.WORK_STORAGE_DIR)
    assert folder != Path(settings.PUBLISH_DIR)
