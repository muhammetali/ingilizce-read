"""The CEFR-J Wordlist: https://www.cefr-j.org/download.html, a workbook in a zip."""

import re
from collections.abc import Iterator
from io import BytesIO
from xml.etree import ElementTree
from zipfile import BadZipFile, ZipFile

from apps.curriculum.models import PartOfSpeech

from .base import ListedWord

_SHEET = "ALL_sep"
"""All levels, with a row of its own for every spelling of a word."""
_HEADER = ("headword", "pos", "CEFR")
_POS = {
    "noun": PartOfSpeech.NOUN,
    "verb": PartOfSpeech.VERB,
    "adjective": PartOfSpeech.ADJ,
    "adverb": PartOfSpeech.ADV,
    "pronoun": PartOfSpeech.PRON,
    "determiner": PartOfSpeech.DET,
    "preposition": PartOfSpeech.ADP,
    "conjunction": PartOfSpeech.SCONJ,
    "number": PartOfSpeech.NUM,
    "modal auxiliary": PartOfSpeech.AUX,
    "interjection": PartOfSpeech.INTJ,
    "infinitive-to": PartOfSpeech.PART,
}
_COORDINATING = frozenset({"and", "but", "nor", "or", "plus", "so", "yet"})
_VERBS_BY_FORM = {"be-verb": "be", "do-verb": "do", "have-verb": "have"}
"""Verbs whose forms have rows of their own. Our texts know the base form only."""

_MAIN = "{http://schemas.openxmlformats.org/spreadsheetml/2006/main}"
_RELATION = "{http://schemas.openxmlformats.org/officeDocument/2006/relationships}id"


def read(file: bytes) -> Iterator[ListedWord]:
    rows = _rows(file)
    if (header := next(rows, None)) != _HEADER:
        raise ValueError(f"The sheet {_SHEET} should begin with {_HEADER}, not with {header}.")
    for headword, kind, level in rows:
        if " " in headword:
            continue  # the words of our texts are single ones
        if kind in _VERBS_BY_FORM:
            if headword == _VERBS_BY_FORM[kind]:
                yield ListedWord(headword, PartOfSpeech.AUX, level)
        elif headword in _COORDINATING and kind == "conjunction":
            yield ListedWord(headword, PartOfSpeech.CCONJ, level)
        elif kind in _POS:
            yield ListedWord(headword, _POS[kind], level)
        else:
            raise ValueError(f"{headword!r} has an unknown part of speech: {kind!r}.")


def _rows(file: bytes) -> Iterator[tuple[str, ...]]:
    """The first cells of every row. A workbook is a zip of XML files that keeps every text once, in a list."""
    try:
        book = ZipFile(BytesIO(file))
        if inner := [name for name in book.namelist() if name.endswith(".xlsx")]:
            book = ZipFile(BytesIO(book.read(inner[0])))
        strings = _xml(book, "sharedStrings.xml")
        texts = ["".join(part.text or "" for part in string.iter(f"{_MAIN}t")) for string in strings]
        sheets = {sheet.get("name"): sheet.get(_RELATION) for sheet in _xml(book, "workbook.xml").iter(f"{_MAIN}sheet")}
        targets = {relation.get("Id"): relation.get("Target") for relation in _xml(book, "_rels/workbook.xml.rels")}
    except (BadZipFile, KeyError) as error:
        raise ValueError(f"This is no workbook: {error}") from error
    if _SHEET not in sheets:
        raise ValueError(f"There is no sheet {_SHEET}.")
    for row in _xml(book, targets[sheets[_SHEET]]).iter(f"{_MAIN}row"):
        cells = {
            re.sub(r"\d+", "", cell.get("r")): texts[int(cell.findtext(f"{_MAIN}v"))]
            for cell in row
            if cell.get("t") == "s"
        }
        yield tuple(cells.get(column, "") for column in "ABC")


def _xml(book: ZipFile, name: str) -> ElementTree.Element:
    return ElementTree.fromstring(book.read(f"xl/{name}"))  # noqa: S314  (a file that we chose and downloaded ourselves)
