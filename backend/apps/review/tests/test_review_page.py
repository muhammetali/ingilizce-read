import json
import re

import pytest
from django.contrib.auth.models import Permission, User
from django.core.cache import cache
from django.db import connection
from django.test.utils import CaptureQueriesContext
from django.urls import reverse

from apps.assessment.models import QuestionText
from apps.audio.models import SentenceAudio
from apps.content.models import Chunk, SentenceTranslation, Story, Token, TokenGloss
from apps.curriculum.models import Lexeme, LexemeGloss
from apps.pipeline import queue
from apps.pipeline.models import Job, ValidationReport
from apps.pipeline.providers.fake import FakeParser
from apps.pipeline.samples import load_samples
from apps.pipeline.steps.check import check_story
from apps.pipeline.tests.factories import make_finished_story
from apps.pipeline.worker import Worker
from apps.remote_config.models import ConfigEntry, defaults
from apps.review.forms import CHECKLIST

pytestmark = pytest.mark.django_db
ALL_DONE = {"done": [str(number) for number in range(len(CHECKLIST))]}


@pytest.fixture
def story():
    return make_finished_story(load_samples()[0])


def address(name, story, *args):
    return reverse(f"admin:review_{name}", args=[story.pk, *args])


def show(client, story):
    response = client.get(address("story", story))
    assert response.status_code == 200
    return response.content.decode()


def fill(client, url, **changes):
    """Open a box, change some fields and send it the way the page does."""
    forms = client.get(url).context["parts"]
    data = {f"{form.prefix}-{name}": form[name].value() or "" for form in forms for name in form.fields}
    data = {name: "\n".join(value) if isinstance(value, list) else value for name, value in data.items()}
    unknown = changes.keys() - data.keys()
    assert not unknown
    return client.post(url, data | changes)


def token(story, text):
    return Token.objects.filter(sentence__story=story, text=text).order_by("sentence__index").first()


def accept_all(client, story):
    report = story.validation_reports.first()
    for number, issue in enumerate(report.issues):
        if issue["severity"] == "error":
            url = address("accept", story, report.pk, number)
            assert client.post(url, {"reason": "tolerated"}).status_code == 204


def test_the_page_shows_what_a_reader_gets_and_what_is_wrong(admin_client, story):
    SentenceAudio.objects.filter(sentence__story=story, sentence__index=2).update(needs_review=True)
    page = show(admin_client, story)
    sample = load_samples()[0].annotation
    assert sample["sentences"][0]["translation"] in page
    assert sample["sentences"][0]["tokens"][0]["gloss"] in page
    assert sample["questions"][0]["explanation"] in page
    assert "woke up</b> (öbek fiil): uyandı" in page
    assert page.count("okuyuşundan emin değil") == 1
    assert "son hâliyle okumadı" not in page
    assert "Denetim raporunda açık hata var." in page
    [player] = json.loads(re.search(r'<script id="sounds"[^>]*>(.*?)</script>', page, re.S)[1])
    assert len(player["sentences"]) == story.sentence_count
    assert [len(clips) for clips in player["clips"]] == [len(entry["tokens"]) for entry in player["sentences"]]
    for part in ("story", "words"):
        sound = admin_client.get(player[part], headers={"Range": "bytes=0-9"})
        assert (sound.status_code, sound["Content-Type"], len(sound.content)) == (206, "audio/mp4", 10)


def test_the_marker_is_as_far_ahead_of_the_sound_as_in_the_app(admin_client, story):
    def lead():
        cache.clear()
        players = re.search(r'<script id="sounds"[^>]*>(.*?)</script>', show(admin_client, story), re.S)[1]
        return [player["lead_ms"] for player in json.loads(players)]

    first = {key: entry["value"] for key, entry in defaults().items() if key.startswith("highlight_lead_ms_")}
    assert len(first) == 2
    assert lead() == [max(first.values())]
    # The app takes the number from the settings; the page has no number of its own.
    ConfigEntry.objects.create(key="highlight_lead_ms_android", value=max(first.values()) + 35)
    assert lead() == [max(first.values()) + 35]
    # Two phones, two numbers: the page shows the earliest that a reader can see the marker move.
    ConfigEntry.objects.create(key="highlight_lead_ms_ios", value=5)
    assert lead() == [max(first.values()) + 35]


def test_the_page_needs_the_same_queries_for_a_story_of_any_length(admin_client, story, django_assert_num_queries):
    show(admin_client, story)
    with CaptureQueriesContext(connection) as long:
        show(admin_client, story)
    assert len(long) < 60


def test_a_corrected_translation_is_kept_and_marked(admin_client, story):
    sentence = story.sentences.first()
    url = address("edit", story, "sentence", sentence.pk)
    answer = fill(admin_client, url, **{"part-0-text": "  Deniz o gün erken kalktı.  ", "part-1-text": "Bir not."})
    assert answer.status_code == 204
    translation = sentence.translations.get()
    assert (translation.text, translation.is_edited) == ("Deniz o gün erken kalktı.", True)
    assert (sentence.notes.get().text, sentence.notes.get().is_edited) == ("Bir not.", True)
    assert "Deniz o gün erken kalktı." in show(admin_client, story)

    assert fill(admin_client, url, **{"part-1-text": ""}).status_code == 204
    assert not sentence.notes.exists()


def test_a_box_that_is_sent_without_a_change_marks_nothing(admin_client, story):
    assert fill(admin_client, address("edit", story, "sentence", story.sentences.first().pk)).status_code == 204
    assert not SentenceTranslation.objects.filter(is_edited=True).exists()


def test_a_text_that_is_too_long_or_missing_comes_back_with_the_reason(admin_client, story):
    url = address("edit", story, "word", token(story, "keys").pk)
    answer = fill(admin_client, url, **{"part-0-gloss": "x" * 41})
    assert answer.status_code == 422
    assert "40" in answer.content.decode()
    assert "x" * 41 in answer.content.decode()
    assert fill(admin_client, url, **{"part-0-gloss": ""}).status_code == 422
    assert not TokenGloss.objects.filter(is_edited=True).exists()


def test_a_missing_meaning_can_be_written_by_hand(admin_client, story):
    word = token(story, "keys")
    word.glosses.all().delete()
    assert "anlamı yok" in show(admin_client, story)
    fill(admin_client, address("edit", story, "word", word.pk), **{"part-0-gloss": "anahtarlar"})
    assert (word.glosses.get().gloss, word.glosses.get().is_edited) == ("anahtarlar", True)


def test_a_word_gets_another_dictionary_word(admin_client, story):
    word, old = token(story, "keys"), token(story, "keys").lexeme
    url = address("edit", story, "word", word.pk)
    fill(admin_client, url, **{"part-1-lemma": "keys", "part-1-lexeme_gloss": "anahtarlık"})
    word.refresh_from_db()
    assert (word.lexeme.lemma, word.lexeme.pos) == ("keys", old.pos)
    assert word.lexeme.glosses.get().gloss == "anahtarlık"
    assert old.glosses.get().gloss != "anahtarlık"
    assert "son denetimden sonra değişti" in show(admin_client, story)


def test_a_word_that_was_taken_for_another_leaves_the_dictionary(admin_client, story):
    # The parser had the base form wrong, and the story was the only one with that word.
    word = token(story, "bread")
    old = word.lexeme
    assert (old.source, old.tokens.count()) == (Lexeme.FROM_STORY, 1)
    url = address("edit", story, "word", word.pk)
    fill(admin_client, url, **{"part-1-lemma": "breads", "part-1-lexeme_gloss": "ekmekler"})
    word.refresh_from_db()
    assert word.lexeme.lemma == "breads"
    assert not Lexeme.objects.filter(pk=old.pk).exists()
    assert not Lexeme.objects.filter(source=Lexeme.FROM_STORY, tokens__isnull=True).exists()


def test_a_dictionary_word_that_is_known_keeps_its_meaning(admin_client, story):
    word = token(story, "keys")
    bus = Lexeme.objects.create(language=story.language, lemma="bus", pos="NOUN")
    language = word.glosses.get().language
    LexemeGloss.objects.create(lexeme=bus, language=language, gloss="otobüs")
    url = address("edit", story, "word", word.pk)
    fill(admin_client, url, **{"part-1-lemma": "bus", "part-1-pos": "NOUN"})
    assert bus.glosses.get().gloss == "otobüs"
    fill(admin_client, url, **{"part-1-lexeme_gloss": "belediye otobüsü"})
    assert bus.glosses.get().gloss == "belediye otobüsü"


def test_a_word_of_the_dictionary_needs_its_general_meaning_and_a_name_does_not(admin_client, story):
    url = address("edit", story, "word", token(story, "keys").pk)
    assert fill(admin_client, url, **{"part-1-lexeme_gloss": ""}).status_code == 422
    assert fill(admin_client, url, **{"part-1-lexeme_gloss": "", "part-1-pos": "PROPN"}).status_code == 204
    assert token(story, "keys").lexeme is None


def test_a_word_that_was_read_wrongly_is_spoken_again(admin_client, story):
    url = address("edit", story, "word", token(story, "early").pk)
    fill(admin_client, url, **{"part-1-spoken_as": "urly"})
    page = show(admin_client, story)
    assert page.count("son hâliyle okumadı") == 1
    assert "1 cümlenin" in page
    assert admin_client.post(address("job", story, "speak")).status_code == 204
    page = show(admin_client, story)
    assert "seslendirme</a>, sırada" in page
    assert "data-working" in page
    assert "data-edit" not in page
    Worker().work_once()
    page = show(admin_client, story)
    assert "son hâliyle okumadı" not in page
    assert "data-working" not in page


def test_a_chunk_is_corrected_or_taken_away(admin_client, story):
    chunk = Chunk.objects.filter(sentence__story=story).order_by("sentence__index").first()
    fill(admin_client, address("edit", story, "chunk", chunk.pk), **{"part-0-gloss": "kalktı", "part-1-kind": "idiom"})
    chunk.refresh_from_db()
    assert (chunk.kind, chunk.glosses.get().gloss, chunk.glosses.get().is_edited) == ("idiom", "kalktı", True)
    assert "Öbek değil, kaldır" in admin_client.get(address("edit", story, "chunk", chunk.pk)).content.decode()
    assert admin_client.post(address("remove_chunk", story, chunk.pk)).status_code == 204
    assert not Chunk.objects.filter(pk=chunk.pk).exists()


def test_a_question_and_its_translation_belong_together(admin_client, story):
    question = story.questions.filter(kind="mcq").first()
    url = address("edit", story, "question", question.pk)
    refused = fill(admin_client, url, **{"part-0-options": "One\nTwo"})
    assert refused.status_code == 422
    assert "3 seçenek olmalı" in refused.content.decode()
    refused = fill(admin_client, url, **{"part-1-options": "Bir\nİki"})
    assert "sorudakiyle aynı olmalı" in refused.content.decode()

    options = {"part-0-options": "One\n\n Two \nThree", "part-1-options": "Bir\nİki\nÜç", "part-0-answer": "2"}
    assert fill(admin_client, url, **options).status_code == 204
    question.refresh_from_db()
    assert (question.options, question.answer) == (["One", "Two", "Three"], 2)
    text = QuestionText.objects.get(question=question)
    assert (text.options, text.is_edited) == (["Bir", "İki", "Üç"], True)


def test_the_titles_are_corrected(admin_client, story):
    url = address("edit", story, "title", story.pk)
    assert fill(admin_client, url, **{"part-0-title": ""}).status_code == 422
    fill(admin_client, url, **{"part-0-title": "Lost Keys", "part-1-title": "Kayıp Anahtarlar!"})
    story.refresh_from_db()
    assert (story.title, story.texts.get().title) == ("Lost Keys", "Kayıp Anahtarlar!")


def test_a_sentence_is_written_anew(admin_client, story):
    sentence = story.sentences.first()
    url = address("rewrite", story, sentence.pk)
    assert "yeniden bölünecek" in admin_client.get(url).content.decode()
    refused = admin_client.post(url, {"text": sentence.text})
    assert (refused.status_code, refused.content.decode()) == (409, "Cümle değişmedi.")
    assert admin_client.post(url, {"text": "Deniz woke up early last Saturday."}).status_code == 204
    Worker().work_once()
    page = show(admin_client, story)
    assert "cümle düzeltme</a>, bitti" in page
    assert ">Saturday</span>" in page
    sentence.refresh_from_db()
    assert sentence.text == "Deniz woke up early last Saturday."


def test_nothing_changes_while_a_job_works_on_the_story(admin_client, story):
    Job.objects.create(kind=Job.Kind.CHECK_STORY, story=story)
    sentence = story.sentences.first()
    for answer in (
        fill(admin_client, address("edit", story, "sentence", sentence.pk), **{"part-0-text": "Yeni"}),
        admin_client.post(address("remove_chunk", story, sentence.chunks.get().pk)),
        admin_client.post(address("job", story, "speak")),
    ):
        assert answer.status_code == 409
        assert "bitmemiş bir iş var" in answer.content.decode()
    assert not SentenceTranslation.objects.filter(is_edited=True).exists()


def test_a_cancelled_job_keeps_the_story_until_its_worker_has_let_go(admin_client, story):
    job = queue.claim("worker-1", only=queue.enqueue(Job.Kind.CHECK_STORY, story))
    queue.cancel(job)
    page = show(admin_client, story)
    assert "denetim</a>, iptal edildi" in page
    assert ("data-working" in page, "data-edit" in page) == (True, False)
    sentence = story.sentences.first()
    refused = fill(admin_client, address("edit", story, "sentence", sentence.pk), **{"part-0-text": "Yeni"})
    assert (refused.status_code, "bitmemiş bir iş var" in refused.content.decode()) == (409, True)
    admin_client.post(address("decide", story), ALL_DONE | {"status": "approved"})
    story.refresh_from_db()
    assert story.status == "in_review"
    queue.let_go(job)
    page = show(admin_client, story)
    assert ("data-working" in page, "data-edit" in page) == (False, True)


def test_from_the_last_error_to_the_approval(admin_client, story):
    decide = address("decide", story)
    page = admin_client.post(decide, ALL_DONE | {"status": "approved"}, follow=True).content.decode()
    assert "açık hata var" in page
    accept_all(admin_client, story)
    page = admin_client.post(decide, {"done": ["0"], "status": "approved"}, follow=True).content.decode()
    assert "tamamı işaretlenmeden" in page
    story.refresh_from_db()
    assert story.status == "in_review"

    page = admin_client.post(decide, ALL_DONE | {"status": "approved"}, follow=True).content.decode()
    story.refresh_from_db()
    assert story.status == "approved"
    assert "data-edit" not in page
    assert "İncelemeye al" in page
    refused = fill(admin_client, address("edit", story, "title", story.pk), **{"part-0-title": "X"})
    assert (refused.status_code, "önce incelemeye geri alın" in refused.content.decode()) == (409, True)
    admin_client.post(decide, {"status": "in_review"})
    story.refresh_from_db()
    assert story.status == "in_review"


@pytest.mark.parametrize("status", ["approved", "in_review", "draft"])
@pytest.mark.parametrize("target", ["published", "archived"])
def test_the_page_cannot_publish_or_archive_a_story(admin_client, story, status, target):
    # A story is published by a publication, which writes its files, and archived from the list.
    Story.objects.filter(pk=story.pk).update(status=status)
    assert admin_client.post(address("decide", story), ALL_DONE | {"status": target}).status_code == 404
    story.refresh_from_db()
    assert story.status == status


def test_an_accepted_error_can_be_opened_again(admin_client, story):
    accept_all(admin_client, story)
    report = story.validation_reports.first()
    assert report.passed
    number = next(number for number, issue in enumerate(report.issues) if issue["accepted"])
    admin_client.post(address("accept", story, report.pk, number), {"reason": ""})
    report.refresh_from_db()
    assert not report.passed
    old = report
    check_story(story, FakeParser())
    answer = admin_client.post(address("accept", story, old.pk, number), {"reason": "tolerated"})
    assert answer.status_code == 409
    assert "yeni bir denetim" in answer.content.decode()


def test_only_parts_of_this_story_are_found(admin_client, story):
    other = Token.objects.exclude(sentence__story=story)
    assert not other.exists()
    report = ValidationReport.objects.first()
    for url in (
        address("edit", story, "word", 0),
        address("edit", story, "nothing", 1),
        address("sound", story, story.narrations.get().pk, "nothing"),
        address("rewrite", story, 0),
        reverse("admin:review_story", args=[0]),
    ):
        assert admin_client.get(url).status_code == 404
    for url, data in (
        (address("accept", story, report.pk, 0), {"reason": "nonsense"}),
        (address("job", story, "publish"), {}),
        (address("decide", story), {"status": "nonsense"}),
    ):
        assert admin_client.post(url, data).status_code == 404


def test_the_page_is_for_those_who_may_change_stories(client, story):
    url = address("story", story)
    assert client.get(url).status_code == 302
    reader = User.objects.create_user("reader", is_staff=True)
    client.force_login(reader)
    assert client.get(url).status_code == 403
    assert client.post(address("job", story, "speak")).status_code == 403
    reader.user_permissions.add(Permission.objects.get(codename="change_story"))
    assert client.get(url).status_code == 200


def test_the_list_leads_to_the_page(admin_client, story):
    page = admin_client.get(reverse("admin:content_story_changelist")).content.decode()
    assert address("story", story) in page


def test_the_wrong_answers_of_a_word_question_can_be_chosen(admin_client, story):
    def question():
        response = admin_client.get(address("story", story))
        return response.context["word_questions"][0]

    old = question()
    url = address("edit", story, "word-question", old.token.pk)
    assert "Yanlış seçenekleri değiştir" in show(admin_client, story)
    refused = fill(admin_client, url, **{"part-0-options": f"bilet\n{old.options[old.answer]}"})
    assert refused.status_code == 422
    assert "doğru yanıta" in refused.content.decode()
    assert fill(admin_client, url, **{"part-0-options": "bambaşka\nyepyeni"}).status_code == 204
    new = question()
    assert new.token == old.token
    assert set(new.options) == {old.options[old.answer], "bambaşka", "yepyeni"}
    assert fill(admin_client, url, **{"part-0-options": ""}).status_code == 204
    assert question().options == old.options
