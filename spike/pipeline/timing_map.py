"""Turn engine phoneme timings into a start and end for each of our words.

The engine reports when every phoneme is spoken, but not which word it belongs to,
and it may join neighbouring words ("of the"). So each of our words is phonemized
on its own and that sequence is aligned against the engine's sequence.
"""

import difflib
from collections import defaultdict
from dataclasses import dataclass

MIN_WORD_MS = 40
MIN_MATCHED_SHARE = 0.5
REVIEW_SHARE = 0.2

_STRESS = "ˈˌ"  # written before the sound they stress
_LENGTH = "ːˑ"  # written after the sound they lengthen


@dataclass(frozen=True)
class Mark:
    """One phoneme (or space, or punctuation) reported by the engine."""

    symbol: str
    start_ms: int
    end_ms: int


@dataclass(frozen=True)
class Word:
    phonemes: str  # our word, phonemized on its own
    length: int  # characters of the shown word, used to share out unmatched time


@dataclass(frozen=True)
class WordTime:
    index: int
    start_ms: int
    end_ms: int
    interpolated: bool


def map_timings(words: list[Word], marks: list[Mark], duration_ms: int) -> list[WordTime]:
    spans = _match(words, marks)
    return _make_monotonic(_fill_gaps(spans, words, duration_ms), duration_ms)


def needs_review(times: list[WordTime]) -> bool:
    return sum(time.interpolated for time in times) > REVIEW_SHARE * len(times)


def _is_sound(symbol: str) -> bool:
    return symbol.isalpha() and symbol not in _STRESS + _LENGTH


def _match(words: list[Word], marks: list[Mark]) -> list[tuple[int, int] | None]:
    ours = [(symbol, index) for index, word in enumerate(words) for symbol in word.phonemes if _is_sound(symbol)]
    theirs = [(position, mark.symbol) for position, mark in enumerate(marks) if _is_sound(mark.symbol)]
    matcher = difflib.SequenceMatcher(
        None, [symbol for symbol, _ in ours], [symbol for _, symbol in theirs], autojunk=False
    )
    hits: dict[int, list[int]] = defaultdict(list)
    for block in matcher.get_matching_blocks():
        for offset in range(block.size):
            hits[ours[block.a + offset][1]].append(theirs[block.b + offset][0])

    matched: list[list[int]] = []  # per word, mark positions; empty when not matched
    for index, word in enumerate(words):
        total = sum(1 for symbol in word.phonemes if _is_sound(symbol))
        found = hits.get(index, [])
        matched.append(found if found and len(found) >= MIN_MATCHED_SHARE * total else [])
    _claim_leftovers(matched, marks, {position for found in hits.values() for position in found})

    spans: list[tuple[int, int] | None] = []
    for found in matched:
        if not found:
            spans.append(None)
            continue
        first, last = found[0], found[-1]
        while first > 0 and marks[first - 1].symbol in _STRESS:
            first -= 1
        while last + 1 < len(marks) and marks[last + 1].symbol in _LENGTH:
            last += 1
        spans.append((marks[first].start_ms, marks[last].end_ms))
    return spans


def _groups(marks: list[Mark]) -> list[list[int]]:
    """Positions of the sounds between two spaces or punctuation marks."""
    groups: list[list[int]] = [[]]
    for position, mark in enumerate(marks):
        if _is_sound(mark.symbol):
            groups[-1].append(position)
        elif mark.symbol not in _STRESS + _LENGTH and groups[-1]:
            groups.append([])
    return [group for group in groups if group]


def _claim_leftovers(matched: list[list[int]], marks: list[Mark], used: set[int]) -> None:
    """Give a sound group no word matched to the unmatched word sitting in that place.

    A short word can be pronounced differently on its own ("a" is read as the
    letter name), so nothing matches although the engine clearly spoke it.
    """
    unused = [group for group in _groups(marks) if used.isdisjoint(group)]
    index = 0
    while index < len(matched):
        if matched[index]:
            index += 1
            continue
        end_of_run = index
        while end_of_run < len(matched) and not matched[end_of_run]:
            end_of_run += 1
        after = matched[index - 1][-1] if index else -1
        before = matched[end_of_run][0] if end_of_run < len(matched) else len(marks)
        free = [group for group in unused if after < group[0] and group[-1] < before]
        count = end_of_run - index
        if count == 1 and free:
            matched[index] = [position for group in free for position in group]
        elif len(free) == count:
            matched[index:end_of_run] = free
        index = end_of_run


def _fill_gaps(
    spans: list[tuple[int, int] | None], words: list[Word], duration_ms: int
) -> list[tuple[int, int, bool]]:
    """Share the time between matched neighbours among unmatched words, by word length."""
    filled: list[tuple[int, int, bool]] = []
    index = 0
    while index < len(spans):
        if spans[index] is not None:
            filled.append((*spans[index], False))
            index += 1
            continue
        end_of_run = index
        while end_of_run < len(spans) and spans[end_of_run] is None:
            end_of_run += 1
        left = filled[-1][1] if filled else 0
        right = spans[end_of_run][0] if end_of_run < len(spans) else duration_ms
        right = max(right, left)
        total = sum(max(word.length, 1) for word in words[index:end_of_run])
        used = 0
        for word in words[index:end_of_run]:
            start = left + (right - left) * used // total
            used += max(word.length, 1)
            filled.append((start, left + (right - left) * used // total, True))
        index = end_of_run
    return filled


def _make_monotonic(spans: list[tuple[int, int, bool]], duration_ms: int) -> list[WordTime]:
    times: list[WordTime] = []
    previous_end = 0
    for index, (start, end, interpolated) in enumerate(spans):
        start = max(start, previous_end)
        end = min(max(end, start + MIN_WORD_MS), duration_ms)
        start = min(start, end)
        times.append(WordTime(index, start, end, interpolated))
        previous_end = end
    return times
