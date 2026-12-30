"""Turn engine phoneme timings into a start and end for each of our words.

The engine reports when every phoneme is spoken, but not which word it belongs to,
and it may join neighbouring words ("of the"). So each of our words is phonemized
on its own and that sequence is aligned against the engine's sequence.
"""

import difflib
from collections import defaultdict
from typing import NamedTuple

from .providers.base import WordTime

MIN_WORD_MS = 40
MIN_MATCHED_SHARE = 0.5

_STRESS = "ˈˌ"  # written before the sound they stress
_LENGTH = "ːˑ"  # written after the sound they lengthen


# Sounds that change with their neighbours and stay the same word: "it is" has another t than "it".
_VARIANTS = str.maketrans("ɾᵻɐ", "tɪə")


class Mark(NamedTuple):
    """One phoneme (or space, or punctuation) reported by the engine."""

    symbol: str
    start_ms: int
    end_ms: int


class Word(NamedTuple):
    phonemes: str
    """Our word, phonemized on its own."""
    length: int
    """Its characters, to share out time that nothing else explains."""


class _Span(NamedTuple):
    start_ms: int
    end_ms: int
    is_different: bool


def map_timings(words: list[Word], marks: list[Mark], duration_ms: int) -> list[WordTime]:
    spans = _match(words, marks)
    return _make_monotonic(_fill_gaps(spans, words, duration_ms), duration_ms)


def _is_sound(symbol: str) -> bool:
    return symbol.isalpha() and symbol not in _STRESS + _LENGTH


def _sounds(phonemes: str) -> list[str]:
    return [symbol.translate(_VARIANTS) for symbol in phonemes if _is_sound(symbol)]


def _match(words: list[Word], marks: list[Mark]) -> list[_Span | None]:
    ours = [(symbol, index) for index, word in enumerate(words) for symbol in _sounds(word.phonemes)]
    theirs = [
        (position, mark.symbol.translate(_VARIANTS)) for position, mark in enumerate(marks) if _is_sound(mark.symbol)
    ]
    matcher = difflib.SequenceMatcher(
        None, [symbol for symbol, _ in ours], [symbol for _, symbol in theirs], autojunk=False
    )
    hits: dict[int, list[int]] = defaultdict(list)
    for block in matcher.get_matching_blocks():
        for offset in range(block.size):
            hits[ours[block.a + offset][1]].append(theirs[block.b + offset][0])

    matched: list[list[int]] = []  # per word, mark positions; empty when not matched
    different: list[bool] = []
    for index, word in enumerate(words):
        found, total = hits.get(index, []), len(_sounds(word.phonemes))
        matched.append(found if found and len(found) >= MIN_MATCHED_SHARE * total else [])
        different.append(len(found) < total)
    _claim_leftovers(matched, marks, {position for found in hits.values() for position in found})

    spans: list[_Span | None] = []
    for found, is_different in zip(matched, different, strict=True):
        if not found:
            spans.append(None)
            continue
        first, last = found[0], found[-1]
        while first > 0 and marks[first - 1].symbol in _STRESS:
            first -= 1
        while last + 1 < len(marks) and marks[last + 1].symbol in _LENGTH:
            last += 1
        spans.append(_Span(marks[first].start_ms, marks[last].end_ms, is_different))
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


def _fill_gaps(spans: list[_Span | None], words: list[Word], duration_ms: int) -> list[WordTime]:
    """Share the time between matched neighbours among unmatched words, by word length."""
    filled: list[WordTime] = []
    index = 0
    while index < len(spans):
        if span := spans[index]:
            filled.append(WordTime(span.start_ms, span.end_ms, is_different=span.is_different))
            index += 1
            continue
        end_of_run = index
        while end_of_run < len(spans) and spans[end_of_run] is None:
            end_of_run += 1
        left = filled[-1].end_ms if filled else 0
        following = spans[end_of_run] if end_of_run < len(spans) else None
        right = max(following.start_ms if following else duration_ms, left)
        total = sum(max(word.length, 1) for word in words[index:end_of_run])
        used = 0
        for word in words[index:end_of_run]:
            start = left + (right - left) * used // total
            used += max(word.length, 1)
            filled.append(WordTime(start, left + (right - left) * used // total, is_guessed=True))
        index = end_of_run
    return filled


def _make_monotonic(times: list[WordTime], duration_ms: int) -> list[WordTime]:
    result: list[WordTime] = []
    previous_end = 0
    for time in times:
        start = max(time.start_ms, previous_end)
        end = min(max(time.end_ms, start + MIN_WORD_MS), duration_ms)
        result.append(time._replace(start_ms=min(start, end), end_ms=end))
        previous_end = end
    return result
