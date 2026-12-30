"""Whether the reader can know the words."""

from collections import Counter
from collections.abc import Iterable
from dataclasses import dataclass, field
from decimal import Decimal

from django.utils.formats import number_format

from apps.content.models import Token
from apps.curriculum.models import Level, Lexeme, PartOfSpeech
from apps.pipeline.language.rules import rules_of

from .base import Issue, Severity, Subject

MIN_TARGET_USES = 2
MAX_PROPER_NAMES = 6


@dataclass
class Vocabulary:
    """The dictionary words of a text, sorted by what a reader of the level knows. Names and digits do not count."""

    count: int = 0
    known: int = 0
    """How many words are of the level, below it, or taught by the story."""
    above: dict[Lexeme, str] = field(default_factory=dict)
    """Words of a higher level, with the code of that level."""
    unknown: set[Lexeme] = field(default_factory=set)
    """Words whose level nobody has set."""

    @property
    def known_ratio(self) -> Decimal:
        return Decimal(self.known) / self.count if self.count else Decimal(1)


def vocabulary(words: Iterable[Token], level: Level, targets: Iterable[Lexeme]) -> Vocabulary:
    taught = set(targets)
    result = Vocabulary()
    for lexeme in (word.lexeme for word in words if word.lexeme):
        fits = lexeme.level is not None and lexeme.level.order <= level.order
        result.count += 1
        result.known += fits or lexeme in taught
        if lexeme.level is None:
            result.unknown.add(lexeme)
        elif not fits:
            result.above[lexeme] = lexeme.level.code
    return result


def story_vocabulary(subject: Subject) -> Vocabulary:
    return vocabulary(subject.words, subject.level, subject.targets)


def coverage(subject: Subject) -> list[Issue]:
    found, needed = story_vocabulary(subject), subject.level.min_known_ratio
    if found.known_ratio >= needed:
        return []
    strange = {lexeme.lemma: code for lexeme, code in found.above.items() if lexeme not in subject.targets}
    strange |= {lexeme.lemma: "?" for lexeme in found.unknown if lexeme not in subject.targets}
    words = ", ".join(f"{lemma} ({code})" for lemma, code in sorted(strange.items()))
    message = (
        f"Bilinen kelime oranı {_percent(found.known_ratio)}; en az {_percent(needed)} olmalı. Bilinmeyen: {words}."
    )
    return [Issue("coverage", Severity.ERROR, message)]


def _percent(ratio: Decimal) -> str:
    return f"%{number_format(ratio * 100, 1)}"


def new_lexemes(subject: Subject) -> list[Issue]:
    above, allowed = story_vocabulary(subject).above, subject.level.max_new_lexemes
    if len(above) <= allowed:
        return []
    words = ", ".join(sorted(lexeme.lemma for lexeme in above))
    message = f"Seviyenin üstünde {len(above)} sözcük var; en çok {allowed} olabilir: {words}."
    return [Issue("new_lexemes", Severity.ERROR, message)]


def unknown_lexeme(subject: Subject) -> list[Issue]:
    if not (unknown := story_vocabulary(subject).unknown):
        return []
    words = ", ".join(sorted(lexeme.lemma for lexeme in unknown))
    return [Issue("unknown_lexeme", Severity.WARNING, f"Seviyesi bilinmeyen sözcükler: {words}.")]


def target_usage(subject: Subject) -> list[Issue]:
    uses = Counter(word.lexeme for word in subject.words if word.lexeme)
    return [
        Issue(
            "target_usage",
            Severity.WARNING,
            f"Hedef sözcük “{target.lemma}” {uses[target]} kez geçiyor; en az {MIN_TARGET_USES} kez geçmeli.",
        )
        for target in subject.targets
        if uses[target] < MIN_TARGET_USES
    ]


def proper_names(subject: Subject) -> list[Issue]:
    names = story_names(subject)
    if len(names) <= MAX_PROPER_NAMES:
        return []
    message = f"{len(names)} farklı özel ad var; en çok {MAX_PROPER_NAMES} olmalı: {', '.join(names)}."
    return [Issue("proper_names", Severity.WARNING, message)]


def story_names(subject: Subject) -> list[str]:
    titles = rules_of(subject.language_code).abbreviations  # the "Mrs" of "Mrs. Clark" is no name of its own
    return sorted({word.lemma for word in subject.words if word.pos == PartOfSpeech.PROPN} - titles)


def banned_terms(subject: Subject) -> list[Issue]:
    return [
        Issue("banned_terms", Severity.ERROR, f"“{word.text}” yasaklı sözcüklerden.", sentence.index)
        for sentence in subject.sentences
        for word in sentence.words
        if {word.text.lower(), word.lemma.lower()} & subject.banned_terms
    ]


def question_words(subject: Subject) -> list[Issue]:
    """A question may use the words of its story. Others should be easy: nobody explains them."""
    seen = {form.lower() for word in subject.words for form in (word.text, word.lemma)}
    hard = {
        lemma: level.code if level else "?"
        for lemma, level in subject.question_words
        if lemma.lower() not in seen and (level is None or level.order > subject.level.order)
    }
    if not hard:
        return []
    words = ", ".join(f"{lemma} ({code})" for lemma, code in sorted(hard.items()))
    return [Issue("question_words", Severity.WARNING, f"Sorularda hikâyede geçmeyen zor sözcükler: {words}.")]
