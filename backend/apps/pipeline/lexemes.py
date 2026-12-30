"""From a word of a text to the word of the dictionary."""

from apps.curriculum.models import Language, Lexeme, PartOfSpeech

from .language.words import WordForm


def is_dictionary_word(form: WordForm) -> bool:
    """Names and numbers written in digits are none."""
    return form.pos != PartOfSpeech.PROPN and not any(character.isdigit() for character in form.lemma)


def find_lexeme(form: WordForm, language: Language) -> Lexeme | None:
    same_lemma = language.lexemes.filter(lemma=form.lemma).select_related("level")
    if exact := same_lemma.filter(pos=form.pos).first():
        return exact
    # The parser may have the part of speech wrong. A word list that knows the word as something else is right.
    return same_lemma.filter(level__isnull=False).order_by("level__order", "pos").first()


def lexeme_of(form: WordForm, language: Language) -> Lexeme | None:
    """The dictionary word, which is added when nobody knows it yet."""
    if not is_dictionary_word(form):
        return None
    return find_lexeme(form, language) or Lexeme.objects.create(
        language=language, lemma=form.lemma, pos=form.pos, source=Lexeme.FROM_STORY
    )
