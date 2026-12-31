import io
import re
import zipfile
from xml.sax.saxutils import escape

import pytest
from django.contrib.admin.sites import site
from django.core.management import CommandError, call_command

from apps.curriculum.models import Lexeme
from apps.curriculum.tests.factories import make_language, make_level
from apps.pipeline.wordlists import READERS
from apps.pipeline.wordlists.base import ListedWord

MAIN = 'xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"'
RELATIONS = "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
HEADER = ("headword", "pos", "CEFR", "CoreInventory 1")


def workbook(*rows, header=HEADER, sheet="ALL_sep"):
    """A file as the project publishes it: a sheet for people, then the one with a row for every spelling."""
    texts = [text for row in (header, *rows) for text in row]
    cells, number = "", 0
    for index, row in enumerate((header, *rows), start=1):
        cells += f'<row r="{index}">'
        for column, _ in zip("ABCD", row, strict=False):
            cells += f'<c r="{column}{index}" t="s"><v>{number}</v></c>'
            number += 1
        cells += "</row>"
    file = io.BytesIO()
    with zipfile.ZipFile(file, "w") as archive:
        archive.writestr(
            "xl/workbook.xml",
            f'<workbook {MAIN} xmlns:r="{RELATIONS}"><sheets><sheet name="README" r:id="rId1"/>'
            f'<sheet name="{sheet}" r:id="rId2"/></sheets></workbook>',
        )
        archive.writestr(
            "xl/_rels/workbook.xml.rels",
            '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
            '<Relationship Id="rId1" Target="worksheets/sheet1.xml"/>'
            '<Relationship Id="rId2" Target="worksheets/sheet2.xml"/></Relationships>',
        )
        # Part of a word may have a style of its own, which cuts its text in two.
        strings = "".join(f"<si><r><t>{escape(t[:1])}</t></r><r><t>{escape(t[1:])}</t></r></si>" for t in texts)
        archive.writestr("xl/sharedStrings.xml", f"<sst {MAIN}>{strings}</sst>")
        archive.writestr("xl/worksheets/sheet1.xml", f"<worksheet {MAIN}><sheetData/></worksheet>")
        archive.writestr("xl/worksheets/sheet2.xml", f"<worksheet {MAIN}><sheetData>{cells}</sheetData></worksheet>")
    return file.getvalue()


def read(*rows, **options):
    return list(READERS["cefrj"](workbook(*rows, **options)))


@pytest.mark.parametrize(
    ("headword", "kind", "pos"),
    [
        ("lamp", "noun", "NOUN"),
        ("quickly", "adverb", "ADV"),
        ("and", "conjunction", "CCONJ"),
        ("because", "conjunction", "SCONJ"),
        ("can", "modal auxiliary", "AUX"),
        ("to", "infinitive-to", "PART"),
        ("be", "be-verb", "AUX"),
    ],
)
def test_the_kinds_of_the_list_are_parts_of_speech(headword, kind, pos):
    assert read((headword, kind, "A1")) == [ListedWord(headword, pos, "A1")]


def test_only_what_can_be_a_word_of_a_story_is_read():
    """We cut texts into single words, and the parser turns a form of a verb into its base form."""
    rows = [("bus stop", "noun", "A2"), ("were", "be-verb", "A1"), ("'s", "be-verb", "A1"), ("bus", "noun", "A1")]
    assert read(*rows) == [ListedWord("bus", "NOUN", "A1")]


def test_the_file_is_taken_as_it_was_downloaded():
    outer = io.BytesIO()
    with zipfile.ZipFile(outer, "w") as archive:
        archive.writestr("List Ver1.xlsx", workbook(("lamp", "noun", "A1")))
    assert list(READERS["cefrj"](outer.getvalue())) == [ListedWord("lamp", "NOUN", "A1")]


@pytest.mark.parametrize(
    ("options", "message"),
    [
        ({"sheet": "Words"}, "ALL_sep"),
        ({"header": ("word", "kind", "CEFR", "")}, "headword"),
        ({"rows": [("lamp", "thing", "A1")]}, "thing"),
    ],
)
def test_a_file_that_looks_different_is_refused(options, message):
    with pytest.raises(ValueError, match=message):
        read(*options.pop("rows", ()), **options)


@pytest.fixture
def levels(db):
    language = make_language(code="en")
    return {code: make_level(language=language, code=code, order=order) for order, code in enumerate(("A1", "B1"), 1)}


@pytest.fixture
def take(levels, tmp_path):
    def run(*rows):
        file = tmp_path / "list.xlsx"
        file.write_bytes(workbook(*rows))
        call_command("import_wordlist", str(file), language="en", source="cefrj")

    return run


def words():
    return {word.key: (word.level and word.level.code, word.source) for word in Lexeme.objects.select_related("level")}


def test_the_words_come_in_the_form_that_stories_have(take):
    """Lower case, unless the language writes them with a capital; one word, however often the list spells it."""
    take(("TV", "noun", "B1"), ("Monday", "noun", "A1"), ("A.M.", "adverb", "B1"), ("a.m.", "adverb", "A1"))
    assert words() == {"tv|NOUN": ("B1", "cefrj"), "Monday|NOUN": ("A1", "cefrj"), "a.m|ADV": ("A1", "cefrj")}


def test_a_second_time_changes_nothing(take, capsys):
    rows = [("lamp", "noun", "A1"), ("run", "verb", "B1")]
    take(*rows)
    before = list(Lexeme.objects.values())
    assert capsys.readouterr().out == "2 added, 0 changed\n"
    take(*rows)
    assert list(Lexeme.objects.values()) == before
    assert capsys.readouterr().out == "0 added, 0 changed\n"


def test_the_file_may_come_through_the_standard_input(levels, monkeypatch):
    """That is how it gets into a container: docker exec -i ... <file"""
    monkeypatch.setattr("sys.stdin", io.TextIOWrapper(io.BytesIO(workbook(("lamp", "noun", "A1")))))
    call_command("import_wordlist", "-", language="en", source="cefrj")
    assert words() == {"lamp|NOUN": ("A1", "cefrj")}


def test_a_newer_list_changes_its_own_words_and_removes_none(take):
    take(("lamp", "noun", "A1"), ("run", "verb", "B1"))
    take(("lamp", "noun", "B1"))
    assert words() == {"lamp|NOUN": ("B1", "cefrj"), "run|VERB": ("B1", "cefrj")}


def test_words_of_others_keep_their_level(take, levels):
    language = levels["A1"].language
    Lexeme.objects.create(language=language, lemma="hundred", pos="NUM", level=levels["A1"], source=Lexeme.BASIC)
    Lexeme.objects.create(language=language, lemma="lamp", pos="NOUN", level=levels["A1"], source=Lexeme.FROM_STORY)
    take(("hundred", "number", "B1"), ("lamp", "noun", "B1"))
    assert words() == {"hundred|NUM": ("A1", Lexeme.BASIC), "lamp|NOUN": ("A1", Lexeme.FROM_STORY)}


def test_a_word_that_waited_for_its_level_gets_it(take, levels):
    """Also when the parser took it for something else: then the lowest level of the word counts, as for new texts."""
    language = levels["A1"].language
    Lexeme.objects.create(language=language, lemma="lamp", pos="NOUN", level=None, source=Lexeme.FROM_STORY)
    Lexeme.objects.create(language=language, lemma="laugh", pos="NOUN", level=None, source=Lexeme.FROM_STORY)
    Lexeme.objects.create(language=language, lemma="sam", pos="NOUN", level=None, source=Lexeme.FROM_STORY)
    take(("lamp", "noun", "B1"), ("laugh", "verb", "A1"), ("laugh", "adjective", "B1"))
    assert words() == {
        "lamp|NOUN": ("B1", "cefrj"),
        "laugh|NOUN": ("A1", "cefrj"),
        "laugh|VERB": ("A1", "cefrj"),
        "laugh|ADJ": ("B1", "cefrj"),
        "sam|NOUN": (None, Lexeme.FROM_STORY),
    }


def test_a_level_that_the_language_lacks_leaves_nothing_behind(take):
    with pytest.raises(CommandError, match="C2"):
        take(("lamp", "noun", "A1"), ("arcane", "adjective", "C2"))
    assert words() == {}


def test_a_level_given_in_the_panel_survives_the_next_import(take, levels, rf, admin_user):
    take(("lamp", "noun", "B1"))
    lamp = Lexeme.objects.get()
    request = rf.post("/")
    request.user = admin_user
    panel = site.get_model_admin(Lexeme)
    values = {"language": lamp.language_id, "lemma": "lamp", "pos": "NOUN", "level": levels["A1"].pk}
    form = panel.get_form(request, lamp)(values | {"source": lamp.source}, instance=lamp)
    assert form.is_valid(), form.errors
    panel.save_model(request, form.save(commit=False), form, change=True)
    take(("lamp", "noun", "B1"))
    assert words() == {"lamp|NOUN": ("A1", Lexeme.MANUAL)}


def test_every_source_can_be_kept_in_the_database():
    longest = Lexeme._meta.get_field("source").max_length
    assert all(re.fullmatch(r"[a-z]+", name) and len(name) <= longest for name in READERS)
