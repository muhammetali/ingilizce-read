import pytest
from django.contrib.auth.models import Permission, User
from django.urls import reverse

from apps.content.models import Story, TokenGloss
from apps.content.services import change_status
from apps.pipeline.models import Job
from apps.pipeline.worker import Worker
from apps.publishing.models import Release
from apps.publishing.services import publish_course
from apps.publishing.tests.factories import make_course, make_course_unit, make_ready_story

pytestmark = pytest.mark.django_db


@pytest.fixture
def course():
    return make_course(title="İngilizce")


@pytest.fixture
def unit(course):
    return make_course_unit(course)


def address(course):
    return reverse("admin:review_publish", args=[course.pk])


def show(client, course):
    response = client.get(address(course))
    assert response.status_code == 200
    return response.content.decode()


def test_the_course_list_leads_to_the_page(admin_client, course):
    assert address(course) in admin_client.get(reverse("admin:curriculum_course_changelist")).content.decode()


def test_the_page_shows_what_would_change_and_writes_nothing(admin_client, course, unit):
    stories = [make_ready_story(course, unit, order=order) for order in (1, 2, 3)]
    for story, title in zip(stories, ("The First", "The Second", "The Third"), strict=True):
        Story.objects.filter(pk=story.pk).update(title=title)
    publish_course(course)
    TokenGloss.objects.filter(token__sentence__story=stories[0]).update(gloss="başka")
    change_status(stories[1], Story.Status.ARCHIVED)
    change_status(stories[2], Story.Status.IN_REVIEW)
    make_ready_story(course, unit, order=4)
    page = show(admin_client, course)
    parts = {part.split("</h2>")[0]: part for part in page.split("<h2>")[1:]}
    assert list(parts) == ["Yeni", "Güncellenen", "Çıkan", "Eski hâliyle kalan"]
    for heading, title in zip(parts, ("The Wrong Bus", "The First", "The Second", "The Third"), strict=True):
        assert parts[heading].count("<li>") == 1
        assert f"<li>{title}</li>" in parts[heading]
    assert Release.objects.count() == 1
    assert not Job.objects.exists()


def test_the_page_says_when_there_is_nothing_new(admin_client, course, unit):
    make_ready_story(course, unit)
    assert "fark yok" not in show(admin_client, course)
    publish_course(course)
    assert "fark yok" in show(admin_client, course)


def test_a_story_that_cannot_be_built_is_named_with_the_reason(admin_client, course, unit):
    make_ready_story(course, unit)
    broken = make_ready_story(course, unit, order=2)
    Story.objects.filter(pk=broken.pk).update(title="The Silent One")
    broken.narrations.all().delete()
    assert "<li>The Silent One: " in show(admin_client, course)


def test_a_course_without_stories_cannot_be_published(admin_client, course):
    page = show(admin_client, course)
    assert "etkin bir sesi yok" in page
    assert 'value="Yayınla"' not in page


def test_publishing_is_a_job_of_the_worker(admin_client, admin_user, course, unit):
    make_ready_story(course, unit)
    response = admin_client.post(address(course), {"notes": "İlk ünite"}, follow=True)
    job = Job.objects.get()
    assert "Yayın sıraya alındı" in response.content.decode()
    assert response.redirect_chain == [(reverse("admin:pipeline_job_change", args=[job.pk]), 302)]
    assert (job.course, job.story, job.status) == (course, None, Job.Status.QUEUED)
    assert "bitmemiş bir iş var" in admin_client.post(address(course), {"notes": ""}).content.decode()
    assert Worker().work_once()
    release = Release.objects.get()
    assert (release.notes, release.created_by, release.is_current) == ("İlk ünite", admin_user, True)


def test_publishing_needs_its_own_right(client, course):
    user = User.objects.create_user("editor", is_staff=True)
    user.user_permissions.add(Permission.objects.get(codename="change_course"))
    client.force_login(user)
    assert client.get(address(course)).status_code == 403
    assert client.post(address(course)).status_code == 403
    user.user_permissions.add(Permission.objects.get(codename="add_release"))
    assert client.get(address(course)).status_code == 200
