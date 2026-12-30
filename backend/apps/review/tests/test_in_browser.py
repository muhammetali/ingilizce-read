"""The script of the review page. The sound itself is not played here: this browser cannot decode it.

Which word is spoken when is tested in review.test.mjs, and everything that the server decides in test_review_page.py.
"""

import re
from collections.abc import Iterator

import pytest
from django.conf import settings
from django.db import connections
from django.urls import reverse

from apps.content.models import SentenceTranslation
from apps.pipeline.models import Job
from apps.pipeline.samples import load_samples
from apps.pipeline.tests.factories import make_finished_story
from apps.pipeline.worker import Worker

pytestmark = [pytest.mark.browser, pytest.mark.django_db(transaction=True)]


@pytest.fixture
def story():
    return make_finished_story(load_samples()[0])


@pytest.fixture
def page(live_server, admin_client, story) -> Iterator:
    """The review page of the story, opened by an administrator. A mistake in the script fails the test."""
    from playwright.sync_api import sync_playwright

    mistakes = []
    with sync_playwright() as playwright:
        browser = playwright.chromium.launch()
        context = browser.new_context(base_url=live_server.url, locale="tr-TR")
        key = admin_client.cookies[settings.SESSION_COOKIE_NAME].value
        context.add_cookies([{"name": settings.SESSION_COOKIE_NAME, "value": key, "url": live_server.url}])
        page = context.new_page()
        page.set_default_timeout(10_000)
        page.on("pageerror", lambda error: mistakes.append(str(error)))
        page.goto(reverse("admin:review_story", args=[story.pk]))
        yield page
        browser.close()
        # While the driver runs, Django sees its event loop and gives the test a second connection to the database.
        connections.close_all()
    assert mistakes == []


def test_a_correction_shows_without_loading_the_page_again(page, story):
    page.evaluate("window.isSamePage = true")
    page.locator("#sentence-1 .translation .edit").click()
    page.locator("dialog textarea").first.fill("Düzeltilmiş çeviri.")
    page.get_by_role("button", name="Kaydet").click()
    page.locator("#sentence-1 .translation", has_text="Düzeltilmiş çeviri.").wait_for()
    assert not page.locator("dialog").is_visible()
    assert page.evaluate("window.isSamePage")
    assert SentenceTranslation.objects.get(sentence__index=1).text == "Düzeltilmiş çeviri."


def test_a_refused_correction_stays_open_with_its_reason(page):
    page.locator('[data-word="0:0"]').click()
    meaning = page.locator("dialog input[type=text]").first
    meaning.evaluate("input => input.removeAttribute('maxlength')")
    meaning.fill("x" * 41)
    page.get_by_role("button", name="Kaydet").click()
    page.locator("dialog .errorlist").wait_for()
    assert meaning.input_value() == "x" * 41
    page.get_by_role("button", name="Vazgeç").click()
    assert not page.locator("dialog").is_visible()

    page.locator("#sentence-0 .text .edit").click()
    page.locator("dialog").get_by_role("button", name="Cümleyi değiştir").click()
    page.locator("dialog .problem", has_text="Cümle değişmedi.").wait_for()


def test_a_chunk_is_removed_with_the_second_button_of_its_box(page):
    before = page.locator(".phrase").count()
    page.locator(".phrase .edit").first.click()
    page.get_by_role("button", name="Öbek değil, kaldır").click()
    page.wait_for_function("count => document.querySelectorAll('.phrase').length === count", arg=before - 1)


def test_the_page_follows_a_job_to_its_end(page, story):
    page.get_by_role("button", name="Yeniden denetle").click()
    page.locator("#state[data-working]").wait_for()
    assert page.locator("[data-edit]").count() == 0
    Worker().work_once()
    page.locator("#state:not([data-working])").wait_for()
    assert page.locator("[data-edit]").count() > 0
    assert story.jobs.get().status == Job.Status.SUCCEEDED


def test_a_story_is_approved_once_everything_is_ticked_and_accepted(page, story):
    approve = page.get_by_role("button", name="Onayla")
    assert approve.is_disabled()
    for box in page.locator(".decision input[type=checkbox]").all():
        box.check()
    assert approve.is_disabled()
    accept = page.get_by_role("button", name=re.compile("^Kabul$"))
    for left in range(accept.count() - 1, -1, -1):
        accept.first.click()
        page.wait_for_function(
            "count => document.querySelectorAll('#report button[value=tolerated]').length === count", arg=left
        )
    assert approve.is_enabled()
    approve.click()
    page.locator(".messagelist", has_text="onaylı").wait_for()
    story.refresh_from_db()
    assert story.status == "approved"
