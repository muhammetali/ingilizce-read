"""Length, characters and repetition."""

from django.utils.formats import number_format

from apps.pipeline.language.text import normalize_text

from .base import CheckedSentence, Issue, Severity, Subject


def length(subject: Subject) -> list[Issue]:
    count, level = len(subject.words), subject.level
    if level.min_words <= count <= level.max_words:
        return []
    message = f"Hikâye {count} kelime; {level.min_words} ile {level.max_words} arasında olmalı."
    return [Issue("length", Severity.ERROR, message)]


def sentence_length(subject: Subject) -> list[Issue]:
    longest = subject.level.max_sentence_words
    return [
        Issue(
            "sentence_length",
            Severity.ERROR,
            f"Cümle {len(sentence.words)} kelime; en çok {longest} olabilir.",
            sentence.index,
        )
        for sentence in subject.sentences
        if len(sentence.words) > longest
    ]


def avg_sentence_length(subject: Subject) -> list[Issue]:
    average, allowed = average_length(subject), subject.level.max_avg_sentence_words
    if average <= allowed:
        return []
    message = f"Cümleler ortalama {number_format(average, 1)} kelime; en çok {number_format(allowed, 1)} olmalı."
    return [Issue("avg_sentence_length", Severity.WARNING, message)]


def average_length(subject: Subject) -> float:
    return len(subject.words) / len(subject.sentences) if subject.sentences else 0


def charset(subject: Subject) -> list[Issue]:
    return [
        Issue("charset", Severity.ERROR, "Kıvrık tırnak, çift boşluk, sekme, emoji gibi bir karakter var.", s.index)
        for s in subject.sentences
        if not _is_plain(s)
    ]


def _is_plain(sentence: CheckedSentence) -> bool:
    try:
        return normalize_text(sentence.text) == sentence.text
    except ValueError:
        return False


def digits(subject: Subject) -> list[Issue]:
    if subject.level.digits_allowed:
        return []
    return [
        Issue("digits", Severity.WARNING, f"“{word.text}” yazıyla yazılmalı.", sentence.index)
        for sentence in subject.sentences
        for word in sentence.words
        if any(character.isdigit() for character in word.text)
    ]


def duplicate_sentence(subject: Subject) -> list[Issue]:
    first: dict[str, int] = {}
    issues = []
    for sentence in subject.sentences:
        before = first.setdefault(sentence.text, sentence.index)
        if before != sentence.index:
            message = f"{before + 1}. cümlenin aynısı."
            issues.append(Issue("duplicate_sentence", Severity.WARNING, message, sentence.index))
    return issues


LONG_TEXT = 100


def support_letters(subject: Subject) -> list[Issue]:
    return [
        Issue(
            "support_letters",
            Severity.WARNING,
            f"{language.name} çevirilerde {', '.join(language.extra_letters)} harflerinden hiçbiri yok.",
        )
        for language, text in subject.translations
        if len(text) >= LONG_TEXT and language.extra_letters and not set(language.extra_letters) & set(text.lower())
    ]
