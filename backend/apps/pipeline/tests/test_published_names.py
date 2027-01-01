import pytest
from django.urls import reverse

from apps.content.models import Token
from apps.content.tests.factories import make_story
from apps.curriculum.models import Lexeme
from apps.curriculum.tests.factories import make_level
from apps.pipeline.published_names import fixed_names
from apps.publishing.services import publish_course
from apps.publishing.tests.factories import make_course, make_course_unit, make_ready_story

pytestmark = pytest.mark.django_db


@pytest.fixture
def course():
    return make_course()


@pytest.fixture
def story(course):
    return make_ready_story(course, make_course_unit(course))


def change(client, record, **values):
    """Send the form of a record the way the panel does, with some other values, and read the record again."""
    url = reverse(f"admin:{record._meta.app_label}_{record._meta.model_name}_change", args=[record.pk])
    page = client.get(url)
    forms = [page.context["adminform"].form]
    for inline in page.context["inline_admin_formsets"]:
        forms += [inline.formset.management_form, *inline.formset.forms]
    data = {form.add_prefix(name): form[name].value() for form in forms for name in form.fields}
    data = {name: "" if value is None else value for name, value in data.items()}
    answer = client.post(url, data | values)
    assert answer.status_code == 302, answer.context["adminform"].form.errors
    record.refresh_from_db()
    return page.content.decode()


def test_the_code_of_a_voice_stays_once_a_sound_with_it_is_published(admin_client, course, story):
    voice = course.learning_language.voices.get()
    assert fixed_names(voice) == ()
    assert 'name="code"' in change(admin_client, voice, code="spelled-right")
    assert voice.code == "spelled-right"

    publish_course(course)
    assert fixed_names(voice) == ("code",)
    # The phones have files with this name, and some readers have chosen the voice by it.
    assert 'name="code"' not in change(admin_client, voice, code="another", display_name="Ada")
    assert (voice.code, voice.display_name) == ("spelled-right", "Ada")


def test_the_code_of_a_level_stays_once_a_catalog_names_it(admin_client, course, story):
    level = story.unit.level
    assert fixed_names(level) == ()
    assert 'name="code"' in change(admin_client, level, code="L0")
    assert level.code == "L0"

    publish_course(course)
    assert fixed_names(level) == ("code",)
    assert 'name="code"' not in change(admin_client, level, code="L9", max_words="130")
    assert (level.code, level.max_words) == ("L0", 130)
    # One that came after the catalog, and one of another language that is called the same.
    assert fixed_names(make_level(language=course.learning_language)) == ()
    assert fixed_names(make_level(code="L0")) == ()


def test_a_word_of_the_dictionary_keeps_its_name_once_a_published_story_has_it(admin_client, course, story):
    language = course.learning_language
    draft = make_story(unit=story.unit, order=2)
    in_draft = Lexeme.objects.create(language=language, lemma="tramm", pos="NOUN")
    make_story("The tramm.", unit=story.unit, order=3)
    Token.objects.filter(sentence__story__order=3, text="tramm").update(lexeme=in_draft)
    bus = Lexeme.objects.get(language=language, lemma="bus")
    assert fixed_names(bus) == fixed_names(in_draft) == ()
    page = change(admin_client, in_draft, lemma="tram")
    assert ('name="lemma"' in page, 'name="pos"' in page, in_draft.lemma) == (True, True, "tram")

    publish_course(course)
    assert not draft.packs.exists()
    assert fixed_names(bus) == ("lemma", "pos")
    # The packages and the cards of the readers call the word by these two.
    page = change(admin_client, bus, lemma="coach", pos="VERB", rank="7")
    assert ('name="lemma"' in page, 'name="pos"' in page) == (False, False)
    assert (bus.lemma, bus.pos, bus.rank) == ("bus", "NOUN", 7)
    # What only drafts have is still free.
    assert fixed_names(in_draft) == ()
    change(admin_client, in_draft, pos="PROPN")
    assert in_draft.pos == "PROPN"


def test_other_records_have_no_fixed_names(course):
    assert fixed_names(course) == fixed_names(None) == ()
