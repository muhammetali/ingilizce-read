import re

import pytest
from django.urls import reverse

from apps.api.models import StaffToken
from apps.api.services import issue_token, staff_of

pytestmark = pytest.mark.django_db


@pytest.fixture
def token(admin_user):
    return issue_token(StaffToken(user=admin_user, name="Phone"))


def test_a_token_opens_the_door_for_its_owner(admin_user, token):
    assert staff_of(token) == admin_user
    assert staff_of(token + "x") is None
    assert staff_of("") is None


def test_the_token_itself_is_not_stored(token):
    record = StaffToken.objects.get()
    assert token not in {str(value) for value in vars(record).values()}
    assert staff_of(record.token_hash) is None


@pytest.mark.parametrize("change", [{"is_staff": False}, {"is_active": False}])
def test_a_person_who_left_the_staff_is_locked_out(admin_user, token, change):
    type(admin_user).objects.filter(pk=admin_user.pk).update(**change)
    assert staff_of(token) is None


def test_a_deleted_token_is_locked_out(token):
    StaffToken.objects.all().delete()
    assert staff_of(token) is None


def test_the_panel_shows_a_new_token_once_and_to_its_owner(admin_client, admin_user):
    response = admin_client.post(reverse("admin:api_stafftoken_add"), {"name": "My phone"})
    assert response.status_code == 200
    shown = re.search(r'value="([\w-]{43})"', response.content.decode())[1]
    assert staff_of(shown) == admin_user
    assert "no-store" in response["Cache-Control"]
    assert shown not in str(response.cookies)
    record = StaffToken.objects.get()
    for page in (
        reverse("admin:api_stafftoken_changelist"),
        reverse("admin:api_stafftoken_change", args=[record.pk]),
        reverse("admin:api_stafftoken_history", args=[record.pk]),
    ):
        content = admin_client.get(page).content.decode()
        assert "My phone" in content
        assert shown not in content
        assert record.token_hash not in content
