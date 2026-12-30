import pytest
from django.contrib.auth.models import Permission, User
from django.urls import reverse

from apps.audio.tests.factories import make_voice
from apps.curriculum.tests.factories import make_language
from apps.pipeline import sound
from apps.pipeline.models import Job
from apps.pipeline.worker import Worker

pytestmark = pytest.mark.django_db
LIST = reverse("admin:audio_voice_changelist")


@pytest.fixture
def voice():
    return make_voice(language=make_language(code="en"))


@pytest.fixture
def sampled(admin_client, voice):
    """Asked for in the panel and made by the worker."""
    admin_client.post(LIST, {"action": "make_sample", "_selected_action": [voice.pk]})
    assert Worker().work_once()
    voice.refresh_from_db()
    return voice


def test_a_voice_introduces_itself_in_the_panel(admin_client, admin_user, sampled):
    job = Job.objects.get()
    assert (job.kind, job.status, job.created_by) == (Job.Kind.SAMPLE_VOICE, Job.Status.SUCCEEDED, admin_user)
    address = reverse("admin:audio_voice_sample", args=[sampled.pk])
    assert f'src="{address}?' in admin_client.get(LIST).content.decode()
    response = admin_client.get(address)
    assert (response.status_code, response["Content-Type"]) == (200, "audio/mp4")
    assert sound.length_ms(sound.from_m4a(response.content), sound.OUTPUT_RATE) > 3000


def test_a_new_sample_takes_the_place_of_the_old_file(admin_client, sampled):
    old = sampled.sample
    admin_client.post(LIST, {"action": "make_sample", "_selected_action": [sampled.pk]})
    Worker().work_once()
    sampled.refresh_from_db()
    assert sampled.sample.name != old.name
    assert not old.storage.exists(old.name)
    assert old.storage.exists(sampled.sample.name)


@pytest.mark.parametrize(
    ("asked", "status", "part", "content_range"),
    [
        ("bytes=0-1", 206, slice(0, 2), "bytes 0-1/{size}"),
        ("bytes=10-", 206, slice(10, None), "bytes 10-{last}/{size}"),
        ("bytes=-4", 206, slice(-4, None), "bytes {fourth_last}-{last}/{size}"),
        ("bytes=5-99999999", 206, slice(5, None), "bytes 5-{last}/{size}"),
        ("bytes=99999999-", 416, slice(0, 0), "bytes */{size}"),
        ("lines=1-2", 200, slice(None), None),
        ("bytes=-", 200, slice(None), None),
    ],
)
def test_a_browser_can_ask_for_a_part_of_a_sound(admin_client, sampled, asked, status, part, content_range):
    with sampled.sample.open("rb") as file:
        whole = file.read()
    response = admin_client.get(reverse("admin:audio_voice_sample", args=[sampled.pk]), headers={"range": asked})
    assert (response.status_code, response.content) == (status, whole[part])
    size = len(whole)
    expected = content_range and content_range.format(size=size, last=size - 1, fourth_last=size - 4)
    assert response.headers.get("Content-Range") == expected


def test_a_sound_is_for_staff_who_may_see_voices(client, admin_client, sampled):
    address = reverse("admin:audio_voice_sample", args=[sampled.pk])
    assert client.get(address).status_code == 302
    editor = User.objects.create_user("editor", password="x", is_staff=True)
    client.force_login(editor)
    assert client.get(address).status_code == 403
    editor.user_permissions.add(Permission.objects.get(codename="view_voice"))
    assert client.get(address).status_code == 200
    assert "make_sample" not in client.get(LIST).content.decode()
    assert admin_client.get(reverse("admin:audio_voice_sample", args=[sampled.pk + 1])).status_code == 404
