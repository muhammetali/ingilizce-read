import pytest
from django.db import IntegrityError, transaction
from django.db.models import ProtectedError

from apps.content.models import Chunk, Sentence, SentenceNote, SentenceTranslation, StoryText, Token, TokenGloss
from apps.curriculum.models import Lexeme
from apps.curriculum.tests.factories import make_language

from .factories import make_story

pytestmark = pytest.mark.django_db


def refuses(create, constraint):
    with pytest.raises(IntegrityError, match=constraint), transaction.atomic():
        create()


def test_a_place_in_a_unit_holds_one_story():
    story = make_story()
    refuses(lambda: make_story(unit=story.unit, order=story.order), "story_order")
    make_story(order=story.order)  # another unit may use the same place


def test_a_story_is_written_in_the_language_of_its_level():
    story = make_story()
    assert story.language == story.unit.level.language


def test_a_place_in_a_story_holds_one_sentence():
    story = make_story("The bus stops.")
    refuses(lambda: Sentence.objects.create(story=story, index=0, paragraph_index=0, text="No."), "sentence_index")


def test_words_and_chunks_have_one_place_and_a_length():
    sentence = make_story("The bus stops.").sentences.get()
    word = {"sentence": sentence, "text": "bus", "lemma": "bus", "pos": "NOUN"}
    refuses(lambda: Token.objects.create(index=0, start=4, end=7, **word), "token_index")
    refuses(lambda: Token.objects.create(index=9, start=4, end=4, **word), "token_not_empty")
    chunk = {"sentence": sentence, "kind": Chunk.Kind.FIXED}
    refuses(lambda: Chunk.objects.create(index=0, start_token=2, end_token=1, **chunk), "chunk_not_empty")
    Chunk.objects.create(index=0, start_token=0, end_token=1, **chunk)
    refuses(lambda: Chunk.objects.create(index=0, start_token=2, end_token=2, **chunk), "chunk_index")


def test_each_support_language_has_one_text():
    story, language = make_story("The bus stops."), make_language()
    sentence = story.sentences.get()
    token = sentence.tokens.first()
    chunk = Chunk.objects.create(sentence=sentence, index=0, start_token=0, end_token=1, kind=Chunk.Kind.FIXED)
    for model, values, constraint in (
        (StoryText, {"story": story, "title": "T"}, "story_text_language"),
        (SentenceTranslation, {"sentence": sentence, "text": "T"}, "sentence_translation_language"),
        (SentenceNote, {"sentence": sentence, "text": "T"}, "sentence_note_language"),
        (TokenGloss, {"token": token, "gloss": "T"}, "token_gloss_language"),
        (chunk.glosses.model, {"chunk": chunk, "gloss": "T"}, "chunk_gloss_language"),
    ):
        model.objects.create(language=language, **values)
        refuses(lambda model=model, values=values: model.objects.create(language=language, **values), constraint)


def test_a_word_in_use_cannot_leave_the_dictionary():
    story = make_story("The bus stops.")
    lexeme = Lexeme.objects.create(language=story.language, lemma="bus", pos="NOUN")
    Token.objects.filter(text="bus").update(lexeme=lexeme)
    with pytest.raises(ProtectedError):
        lexeme.delete()
