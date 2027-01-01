"""From a word of a text to the word of the dictionary.

A word that came up in a story is in the dictionary for as long as a story has it: it is added in the transaction
that stores the text, and taken away with the last text that had it.
"""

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
    """The dictionary word, which is added when nobody knows it yet. See `forget_unused` for a text that is not kept."""
    if not is_dictionary_word(form):
        return None
    return find_lexeme(form, language) or Lexeme.objects.create(
        language=language, lemma=form.lemma, pos=form.pos, source=Lexeme.FROM_STORY
    )


def forget_unused(language: Language) -> int:
    """Take the words out of the dictionary that came up in a text and that no story has any more, and count them.

    To be called in the transaction that takes words away from a story. A word with a level stays, whoever gave
    it: a list or a person wanted it in the dictionary.
    """
    unused = language.lexemes.filter(source=Lexeme.FROM_STORY, tokens__isnull=True, target_stories__isnull=True)
    return unused.delete()[1].get(Lexeme._meta.label, 0)
