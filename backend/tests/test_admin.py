"""Every page of the admin panel opens, also for models that are added later."""

import pytest
from django.apps import apps
from django.contrib import admin
from django.contrib.auth.models import Group
from django.test import Client
from django.urls import reverse

from apps.api.models import StaffToken
from apps.audio.tests.factories import make_voice
from apps.content.models import Story
from apps.content.tests.factories import make_story
from apps.curriculum.models import BannedTerm, GrammarTopic, Lexeme
from apps.pipeline.models import Job, LlmCall, StepRun, ValidationReport
from apps.publishing.tests.factories import make_course, make_release
from apps.remote_config.models import ConfigEntry
from apps.remote_config.services import seed_remote_config

MODELS = sorted(admin.site._registry, key=lambda model: model._meta.label)


@pytest.fixture
def records(admin_user):
    """At least one record of every model in the panel."""
    seed_remote_config()
    Group.objects.create(name="Editors")
    StaffToken.objects.create(user=admin_user, name="Phone", token_hash="0" * 64)
    story = make_story("The bus stops.")
    Lexeme.objects.create(language=story.language, lemma="bus", pos="NOUN")
    BannedTerm.objects.create(language=story.language, term="gun")
    GrammarTopic.objects.create(
        language=story.language, code="present", title="Present", intro_level=story.unit.level, order=1
    )
    make_voice(language=story.language)
    make_release(make_course(), 1)
    job = Job.objects.create(kind=Job.Kind.PRODUCE_STORY, story=story)
    StepRun.objects.create(job=job, step="write")
    LlmCall.objects.create(job=job, purpose="story", provider="fake", model="fake", request={"text": "ğ"})
    issues = [{"code": "length", "severity": "error", "sentence_index": 0, "message": "Too <long>"}]
    ValidationReport.objects.create(story=story, passed=False, issues=issues, metrics={"words": 3, "names": ["Tom"]})
    return story


@pytest.mark.django_db
@pytest.mark.parametrize("model", MODELS, ids=lambda model: model._meta.label)
def test_the_list_and_the_forms_of_a_model_open(admin_client, records, model):
    name = f"admin:{model._meta.app_label}_{model._meta.model_name}"
    assert admin_client.get(reverse(f"{name}_changelist")).status_code == 200
    if admin.site._registry[model].has_add_permission(admin_client.get("/").wsgi_request):
        assert admin_client.get(reverse(f"{name}_add")).status_code == 200
    record = model._default_manager.first()
    assert record, "Add one to the `records` fixture."
    assert admin_client.get(reverse(f"{name}_change", args=[record.pk])).status_code == 200


@pytest.mark.django_db
def test_the_panel_needs_a_login(client):
    response = client.get(reverse("admin:index"))
    assert response.status_code == 302
    assert "/login/" in response.url


@pytest.mark.django_db
def test_what_production_writes_cannot_be_typed_in(admin_client, records):
    page = reverse("admin:content_story_change", args=[records.pk])
    form = {"unit": records.unit_id, "order": 1, "brief": "New note", "title": "New", "status": "published"}
    form |= {"texts-TOTAL_FORMS": 0, "texts-INITIAL_FORMS": 0}
    assert admin_client.post(page, form).status_code == 302
    story = Story.objects.get(pk=records.pk)
    assert (story.brief, story.title, story.status) == ("New note", records.title, "draft")


@pytest.mark.django_db
def test_a_wrong_setting_is_refused_with_a_reason(admin_client, records):
    entry = ConfigEntry.objects.get(key="review_daily_limit")
    page = reverse("admin:remote_config_configentry_change", args=[entry.pk])
    response = admin_client.post(page, {"value": '"many"', "is_public": "on"})
    assert "Bu ayarın değeri tam sayı olmalı." in response.content.decode()
    entry.refresh_from_db()
    assert entry.value == 30


@pytest.mark.django_db
def test_the_unit_list_counts_its_stories(admin_client, records):
    make_story(unit=records.unit, order=2)
    page = admin_client.get(reverse("admin:curriculum_unit_changelist"))
    assert page.context["cl"].queryset.get(pk=records.unit_id).story_count == 2


def test_a_name_in_the_panel_never_starts_with_the_wrong_capital():
    """Django makes "I" of "i". In Turkish it is "İ", so a name that starts with it is written with its capital."""
    ours = [model for model in apps.get_models() if model.__module__.startswith("apps.")]
    names = {str(name) for model in ours for name in (model._meta.verbose_name, model._meta.verbose_name_plural)}
    names |= {str(field.verbose_name) for model in ours for field in model._meta.fields + model._meta.many_to_many}
    assert [name for name in sorted(names) if name.startswith("i")] == []


ENTRY = {"username": "admin", "password": "password"}  # what the fixture `admin_user` has


@pytest.fixture
def login():
    return f"{reverse('admin:login')}?next={reverse('admin:content_story_changelist')}"


@pytest.fixture
def two_tabs(admin_user, login):
    """One browser in which the login page was opened in two tabs, and the token in the form of each tab."""
    browser = Client(enforce_csrf_checks=True)
    return browser, [str(browser.get(login).context["csrf_token"]) for _ in range(2)]


@pytest.mark.django_db
def test_a_login_page_from_before_the_login_in_another_tab_leads_on(two_tabs, login):
    browser, tokens = two_tabs
    assert browser.post(login, {**ENTRY, "csrfmiddlewaretoken": tokens[0]}).status_code == 302

    answer = browser.post(login, {**ENTRY, "csrfmiddlewaretoken": tokens[1]}, follow=True)

    assert answer.status_code == 200
    assert answer.request["PATH_INFO"] == reverse("admin:content_story_changelist")


@pytest.mark.django_db
def test_an_outdated_login_page_is_shown_anew_with_a_word_about_it(two_tabs, login):
    browser, tokens = two_tabs
    browser.post(login, {**ENTRY, "csrfmiddlewaretoken": tokens[0]})
    token = browser.get(reverse("admin:index")).context["csrf_token"]
    browser.post(reverse("admin:logout"), {"csrfmiddlewaretoken": token})
    browser.get(login)

    answer = browser.post(login, {**ENTRY, "csrfmiddlewaretoken": tokens[1]}, follow=True)

    assert answer.status_code == 200
    assert "Giriş sayfası eskimişti" in answer.content.decode()
    assert "_auth_user_id" not in browser.session


@pytest.mark.django_db
def test_other_requests_without_a_valid_token_stay_refused(two_tabs, login):
    browser, tokens = two_tabs
    assert Client(enforce_csrf_checks=True).post(login, ENTRY).status_code == 403, "a browser without cookies"
    browser.post(login, {**ENTRY, "csrfmiddlewaretoken": tokens[0]})
    assert browser.post(reverse("admin:logout"), {"csrfmiddlewaretoken": tokens[1]}).status_code == 403
