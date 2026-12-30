import pytest
from django.core.management import CommandError, call_command

from apps.audio.models import Narration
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
        storage.write(path, b"half a fi", content_type="", cache_control="")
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
