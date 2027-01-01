import io

import pytest
from django.apps import apps
from django.core.files.base import ContentFile
from django.core.management import CommandError, call_command
from django.db.models import FileField

from apps.audio.models import Narration, SentenceAudio, Voice, WordRecording
from apps.publishing.integrity import broken_files
from apps.publishing.models import AudioPack, Release, StoryPack, SupportPack
from apps.publishing.services import publish_course
from apps.publishing.storage import publish_storage

from .factories import make_course, make_course_unit, make_ready_story

pytestmark = pytest.mark.django_db


@pytest.fixture(autouse=True)
def published():
    course = make_course()
    make_ready_story(course, make_course_unit(course))
    publish_course(course)


def test_nothing_is_said_when_every_file_is_there(capsys):
    assert list(broken_files()) == []
    call_command("check_files")
    assert "Every file is in its place." in capsys.readouterr().out


def test_every_published_file_is_looked_at():
    audio = AudioPack.objects.get()
    paths = {
        *(StoryPack.objects.get().base_path, SupportPack.objects.get().path, Release.objects.get().manifest_path),
        *(audio.audio_path, audio.timings_path, audio.words_audio_path, audio.words_path),
    }
    storage = publish_storage()
    for path in paths:
        storage.write(path, io.BytesIO(b"half a fi"), content_type="")
    assert set(broken_files()) == {f"{path} is not what was published." for path in paths}
    for path in paths:
        (storage.root / path).unlink()
    assert set(broken_files()) == {f"{path} is missing." for path in paths}


def test_a_lost_sound_is_named_and_the_command_fails(capsys):
    narration = Narration.objects.get()
    narration.file.storage.delete(narration.file.name)
    narration.words_file.storage.delete(narration.words_file.name)
    with pytest.raises(CommandError, match="2 files"):
        call_command("check_files")
    assert f"{narration.file.name} is missing." in capsys.readouterr().err


def recorded_word() -> WordRecording:
    voice = Narration.objects.get().voice
    recording = WordRecording(voice=voice, pronunciation="bus", input_hash="0" * 64, duration_ms=400)
    recording.file.save(f"words/{voice.code}/0000000000000000.wav", ContentFile(b"RIFF"))
    return recording


def test_the_recording_of_a_word_is_looked_for_too():
    """The next story with the word takes the recording from its record, without asking for the file."""
    recording = recorded_word()
    assert list(broken_files()) == []
    recording.file.storage.delete(recording.file.name)
    assert list(broken_files()) == [f"{recording.file.name} is missing."]


def test_every_file_that_a_record_names_is_looked_for():
    """A record that gets a file later is found by itself. A voice may have no sample yet; that is no lost file."""
    every = [(model, field) for model in apps.get_models() for field in model._meta.fields]
    fields = {(model, field.name) for model, field in every if isinstance(field, FileField)}
    assert fields == {
        (Voice, "sample"),
        (SentenceAudio, "file"),
        (WordRecording, "file"),
        (Narration, "file"),
        (Narration, "words_file"),
    }
    recorded_word()
    assert Voice.objects.filter(sample="").exists()
    named = [getattr(record, name) for model, name in fields for record in model.objects.exclude(**{name: ""})]
    assert len(named) == 3
    for file in named:
        file.storage.delete(file.name)
    assert sorted(broken_files()) == sorted(f"{file.name} is missing." for file in named)
