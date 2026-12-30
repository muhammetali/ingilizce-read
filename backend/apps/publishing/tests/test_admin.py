import pytest
from django.contrib.auth.models import Permission, User
from django.urls import reverse

from apps.publishing.models import Release
from apps.publishing.services import publish_course

from .factories import make_course, make_course_unit, make_ready_story

pytestmark = pytest.mark.django_db
LIST = reverse("admin:publishing_release_changelist")


@pytest.fixture
def releases():
    course = make_course()
    make_ready_story(course, make_course_unit(course))
    return [publish_course(course).release for _ in range(2)]


def make_current(client, *releases):
    data = {"action": "make_current", "_selected_action": [release.pk for release in releases]}
    return client.post(LIST, data, follow=True).content.decode()


def current() -> int:
    return Release.objects.get(is_current=True).version


def test_an_earlier_release_can_be_made_current_again(admin_client, releases):
    assert "bu yayını görür" in make_current(admin_client, releases[0])
    assert current() == 1
    assert "zaten geçerli" in make_current(admin_client, releases[0])


def test_only_one_release_can_be_chosen(admin_client, releases):
    assert "Bir yayın seçin" in make_current(admin_client, *releases)
    assert current() == 2


def test_going_back_needs_the_right_to_change_releases(client, releases):
    user = User.objects.create_user("editor", is_staff=True)
    user.user_permissions.add(Permission.objects.get(codename="view_release"))
    client.force_login(user)
    assert "bu yayını görür" not in make_current(client, releases[0])
    assert current() == 2
    user.user_permissions.add(Permission.objects.get(codename="change_release"))
    make_current(client, releases[0])
    assert current() == 1


def test_a_release_shows_its_stories(admin_client, releases):
    page = admin_client.get(reverse("admin:publishing_release_change", args=[releases[0].pk])).content.decode()
    assert "The Wrong Bus" in page
