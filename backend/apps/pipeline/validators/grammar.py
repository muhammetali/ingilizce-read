"""Whether the reader has met the grammar."""

from apps.pipeline.language.grammar import grammar_uses

from .base import Issue, Severity, Subject


def grammar(subject: Subject) -> list[Issue]:
    issues = []
    for sentence in subject.sentences:
        for use in grammar_uses(sentence.parsed, subject.language_code):
            topic = subject.topics.get(use.topic)
            if topic is None or topic.intro_level.order <= subject.level.order:
                continue
            message = f"“{use.words}”: {topic.title} ({topic.code}) {topic.intro_level.code} seviyesinde açılıyor."
            severity = Severity.ERROR if use.is_certain else Severity.WARNING
            issues.append(Issue("grammar", severity, message, sentence.index))
    return issues
