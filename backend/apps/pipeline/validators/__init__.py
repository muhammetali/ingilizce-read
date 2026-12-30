"""The checks of a story. Each looks at one thing and returns what is wrong with it."""

from dataclasses import dataclass
from typing import Any

from . import text, vocabulary
from .base import CheckedSentence, Issue, Severity, Subject
from .grammar import grammar

CHECKS = (
    text.length,
    text.sentence_length,
    text.avg_sentence_length,
    vocabulary.coverage,
    vocabulary.new_lexemes,
    vocabulary.target_usage,
    vocabulary.unknown_lexeme,
    grammar,
    vocabulary.proper_names,
    text.charset,
    text.digits,
    vocabulary.banned_terms,
    text.duplicate_sentence,
    vocabulary.question_words,
    text.support_letters,
)


@dataclass(frozen=True)
class Findings:
    issues: list[Issue]
    metrics: dict[str, Any]

    @property
    def passed(self) -> bool:
        return not any(issue.severity == Severity.ERROR for issue in self.issues)


def check(subject: Subject) -> Findings:
    words = vocabulary.story_vocabulary(subject)
    return Findings(
        issues=[issue for look in CHECKS for issue in look(subject)],
        metrics={
            "words": len(subject.words),
            "sentences": len(subject.sentences),
            "avg_sentence_words": round(text.average_length(subject), 1),
            "known_ratio": round(float(words.known_ratio), 3),
            "above_level": {lexeme.key: code for lexeme, code in sorted(words.above.items(), key=lambda i: i[0].key)},
            "unknown_level": sorted(lexeme.key for lexeme in words.unknown),
            "names": vocabulary.story_names(subject),
        },
    )


__all__ = ["CHECKS", "CheckedSentence", "Findings", "Issue", "Severity", "Subject", "check"]
