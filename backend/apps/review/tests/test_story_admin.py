import pytest
from django.core.files.base import ContentFile
from django.db import connection
from django.test.utils import CaptureQueriesContext
from django.urls import reverse

from apps.audio.tests.factories import make_sentence_audio, make_voice
from apps.content.models import Story, Token
from apps.content.tests.factories import make_story
from apps.curriculum.models import Course, Lexeme
from apps.curriculum.tests.factories import make_language, make_level, make_unit
from apps.pipeline.language.words import WordForm
from apps.pipeline.lexemes import lexeme_of
from apps.pipeline.models import Job
from apps.pipeline.samples import load_samples
from apps.pipeline.worker import Worker

pytestmark = pytest.mark.django_db
LIST = reverse("admin:content_story_changelist")
ADD = reverse("admin:content_story_add")


def act(client, action, *stories, **values):
    data = {"action": action, "_selected_action": [story.pk for story in stories], **values}
    return client.post(LIST, data, follow=True)


def test_from_a_note_to_a_story_that_waits_for_its_review(admin_client, admin_user):
    sample = load_samples()[0]
    english = make_language(code="en")
    unit = make_unit(level=make_level(language=english, max_sentence_words=20))
    Course.objects.create(code="c", title="C", learning_language=english, support_language=make_language(code="tr"))
    make_voice(language=english)
    assert admin_client.post(ADD, {"unit": unit.pk, "order": "", "brief": sample.brief}).status_code == 302
    story = Story.objects.get()
    assert (story.order, story.title, str(story)) == (1, "", f"{unit} 1")

    page = act(admin_client, "produce", story).content.decode()
    assert "üretim sırasında" in page
    assert "hikâye üretimi: sırada" in page
    assert Job.objects.get().created_by == admin_user
    Worker().work_once()
    page = admin_client.get(LIST).content.decode()
    assert "hikâye üretimi: bitti" in page
    story.refresh_from_db()
    assert (story.title, story.status) == (sample.story["title"], "in_review")
    assert admin_client.get(reverse("admin:content_story_change", args=[story.pk])).status_code == 200


def test_the_next_story_goes_to_the_end_of_its_unit(admin_client):
    first = make_story(order=4)
    admin_client.post(ADD, {"unit": first.unit_id, "order": "", "brief": "Next."})
    assert Story.objects.get(brief="Next.").order == 5


def test_a_text_is_never_thrown_away_without_asking(admin_client):
    written, empty = make_story("The bus stops.", brief="A bus."), make_story(brief="A cat.")
    page = act(admin_client, "produce", written, empty).content.decode()
    assert "elle yapılan düzeltmeler silinir" in page
    assert not Job.objects.exists()
    act(admin_client, "produce", written, empty, confirmed="1")
    assert set(Job.objects.values_list("story", flat=True)) == {written.pk, empty.pk}


def test_what_cannot_be_produced_says_why(admin_client):
    page = act(admin_client, "produce", make_story(), make_story("A.", brief="x", status="published"), confirmed=1)
    page = page.content.decode()
    assert "konu notu boş" in page
    assert "önce incelemeye geri alın" in page
    assert not Job.objects.exists()


def test_a_story_is_archived_and_an_archived_one_is_not_archived_again(admin_client):
    story = make_story("The bus stops.")
    act(admin_client, "archive", story)
    story.refresh_from_db()
    assert story.status == "archived"
    assert "durumu değiştirilemez" in act(admin_client, "archive", story).content.decode()


def test_the_list_needs_the_same_queries_for_any_number_of_stories(admin_client, django_assert_num_queries):
    unit = make_unit()

    def add(order):
        story = make_story("One.", unit=unit, order=order)
        Job.objects.create(kind=Job.Kind.PRODUCE_STORY, story=story)

    add(1)
    admin_client.get(LIST)
    with CaptureQueriesContext(connection) as one:
        admin_client.get(LIST)
    for order in range(2, 6):
        add(order)
    with django_assert_num_queries(len(one)):
        admin_client.get(LIST)


def test_the_words_that_only_a_deleted_story_had_leave_the_dictionary(admin_client):
    unit = make_unit()
    story, other = make_story("The zorb stops.", unit=unit, order=1), make_story("The bus stops.", unit=unit, order=2)
    for each in (story, other):
        for word in Token.objects.filter(sentence__story=each):
            word.lexeme = lexeme_of(WordForm(word.lemma, word.pos, is_contraction=False), each.language)
            word.save()
    admin_client.post(reverse("admin:content_story_delete", args=[story.pk]), {"post": "yes"})
    assert not Story.objects.filter(pk=story.pk).exists()
    assert set(Lexeme.objects.values_list("lemma", flat=True)) == {"the", "bus", "stops"}
    act(admin_client, "delete_selected", other, post="yes")
    assert not Lexeme.objects.exists()


@pytest.mark.parametrize("from_the_list", [False, True])
def test_the_sounds_of_a_deleted_story_go_with_it(admin_client, from_the_list, django_capture_on_commit_callbacks):
    story, other = make_story("The bus stops."), make_story("The bus stops.")
    voice = make_voice(language=story.language)
    sounds = [make_sentence_audio(each.sentences.get(), voice) for each in (story, other)]
    storage, names = sounds[0].file.storage, []
    for sound, each in zip(sounds, (story, other), strict=True):
        sound.file.save(f"stories/{each.public_id}/{voice.code}/a.wav", ContentFile(b"sound"))
        names.append(sound.file.name)
    with django_capture_on_commit_callbacks(execute=True):
        if from_the_list:
            act(admin_client, "delete_selected", story, post="yes")
        else:
            admin_client.post(reverse("admin:content_story_delete", args=[story.pk]), {"post": "yes"})
    assert not Story.objects.filter(pk=story.pk).exists()
    assert not storage.exists(f"stories/{story.public_id}")
    assert storage.exists(names[1])
