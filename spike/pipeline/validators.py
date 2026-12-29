"""Checks on a story against the rules of its level. They report problems, they do not fix them.

The word list (coverage, new words) and grammar detection arrive in a later phase.
"""

from dataclasses import dataclass

MAX_PROPER_NAMES = 6
_FORBIDDEN_CHARACTERS = ("‘", "’", "“", "”", "\t")


@dataclass(frozen=True)
class Problem:
    code: str
    severity: str  # "error" or "warning"
    message: str


def errors(problems: list[Problem]) -> list[Problem]:
    return [problem for problem in problems if problem.severity == "error"]


def check_story(base: dict, rules: dict) -> list[Problem]:
    problems: list[Problem] = []
    lengths = [len(sentence["tokens"]) for sentence in base["sentences"]]
    total = sum(lengths)

    if not rules["min_words"] <= total <= rules["max_words"]:
        problems.append(Problem("length", "error", f"{total} words, expected {rules['min_words']}-{rules['max_words']}"))
    for sentence, length in zip(base["sentences"], lengths):
        if length > rules["max_sentence_words"]:
            problems.append(Problem("sentence_length", "error", f"sentence {sentence['index']} has {length} words"))
    average = total / len(lengths)
    if average > rules["max_avg_sentence_words"]:
        problems.append(Problem("avg_sentence_length", "warning", f"average sentence is {average:.1f} words"))

    seen: set[str] = set()
    names: set[str] = set()
    for sentence in base["sentences"]:
        text = sentence["text"]
        if any(mark in text for mark in _FORBIDDEN_CHARACTERS) or "  " in text or any(ord(c) > 0xFFFF for c in text):
            problems.append(Problem("charset", "error", f"sentence {sentence['index']} has characters to normalize"))
        if not rules["digits_allowed"] and any(c.isdigit() for c in text):
            problems.append(Problem("digits", "warning", f"sentence {sentence['index']} writes a number with digits"))
        if text in seen:
            problems.append(Problem("duplicate_sentence", "warning", f"sentence {sentence['index']} is repeated"))
        seen.add(text)
        names |= {t["lemma"] for t in sentence["tokens"] if t["pos"] == "PROPN"}

    if len(names) > MAX_PROPER_NAMES:
        problems.append(Problem("proper_names", "warning", f"{len(names)} different names: {sorted(names)}"))
    return problems
