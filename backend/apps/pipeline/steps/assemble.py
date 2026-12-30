"""One sound out of many: the whole story, and all of its words, each in one file per voice."""

import hashlib
import json
from itertools import pairwise
from typing import NamedTuple

from django.core.files.base import ContentFile

from apps.audio.models import Narration, SentenceAudio, Voice, WordRecording
from apps.audio.selectors import required_voices
from apps.audio.services import delete_unused_files
from apps.content.models import Story
from apps.pipeline import sound
from apps.pipeline.errors import ProductionError
from apps.pipeline.models import Job

from .base import Context, Step

VERSION = 1
"""Raise it when stories must be put together again, because this code does it otherwise now."""
LEAD_IN_MS = 200
SENTENCE_GAP_MS = 300
PARAGRAPH_GAP_MS = 600
TAIL_MS = 400
WORD_GAP_MS = 400
CLIP_MARGIN_MS = 80
"""Silence that belongs to the clip of a word, on both sides."""
MAX_DIFFERENCE_MS = 50
"""Between what went into a file and what a player hears."""
SMEAR_MS = 20
"""The encoder spreads a sound a little into the silence next to it."""
SLOWEST, FASTEST = 90, 170
"""Words per minute."""


class AssemblyError(ProductionError):
    """The parts do not fit together, or the file does not sound like its parts."""

    panel_text = "Hikâyenin sesi birleştirilemedi."
    try_again = False


class Part(NamedTuple):
    samples: bytes
    rate: int


class Joined(NamedTuple):
    samples: bytes
    rate: int
    places: list[int]
    """Where every part starts, in milliseconds."""


class Sources(NamedTuple):
    """What the sound of a story is made from."""

    paragraphs: list[int]
    audios: list[SentenceAudio]
    recordings: dict[str, WordRecording]
    """In the order of the clips in the file of the words."""
    input_hash: str


def _sources(story: Story, voice: Voice) -> Sources:
    sentences = list(story.sentences.all())
    audios = list(SentenceAudio.objects.filter(sentence__story=story, voice=voice).order_by("sentence__index"))
    if not sentences or [audio.sentence_id for audio in audios] != [sentence.pk for sentence in sentences]:
        raise AssemblyError(f"{voice} has recorded {len(audios)} of the {len(sentences)} sentences.")
    forms = dict.fromkeys(form for audio in audios for form in audio.pronunciations)
    known = {
        recording.pronunciation: recording
        for recording in WordRecording.objects.filter(voice=voice, pronunciation__in=forms)
    }
    if missing := forms.keys() - known.keys():
        raise AssemblyError(f"{voice} has not recorded these words: {', '.join(sorted(missing))}.")
    paragraphs = [sentence.paragraph_index for sentence in sentences]
    recordings = {form: known[form] for form in forms}
    return Sources(paragraphs, audios, recordings, _hash(paragraphs, audios, list(recordings.values())))


def is_assembled(story: Story, voice: Voice) -> bool:
    """Whether the sound of the story is made from the recordings that its sentences have now."""
    try:
        sources = _sources(story, voice)
    except AssemblyError:
        return False
    return story.narrations.filter(voice=voice, input_hash=sources.input_hash).exists()


def assemble_story(story: Story, voice: Voice) -> Narration:
    """Put the story together from its recordings, unless that was done with the same ones."""
    paragraphs, audios, recordings, input_hash = _sources(story, voice)
    known = story.narrations.filter(voice=voice).first()
    if known and known.input_hash == input_hash:
        return known

    gaps = [SENTENCE_GAP_MS if before == after else PARAGRAPH_GAP_MS for before, after in pairwise(paragraphs)]
    whole = join([_part(audio) for audio in audios], gaps, LEAD_IN_MS, TAIL_MS)
    timings = [_moved(index, audio.timings, place) for index, (audio, place) in _numbered(audios, whole.places)]
    story_file = sound.to_m4a(whole.samples, whole.rate, sound.story_gain(whole.samples, whole.rate))
    _check(whole, story_file, _silences(timings, whole), [(entry["start_ms"], entry["end_ms"]) for entry in timings])

    words = join(
        [_part(recording) for recording in recordings.values()],
        [WORD_GAP_MS] * (len(recordings) - 1),
        WORD_GAP_MS,
        WORD_GAP_MS,
    )
    clips = [
        [place - CLIP_MARGIN_MS, place + recording.duration_ms + CLIP_MARGIN_MS]
        for recording, place in zip(recordings.values(), words.places, strict=True)
    ]
    words_file = sound.to_m4a(words.samples, words.rate)
    edges = [edge for start, end in clips for edge in ((start, start + SMEAR_MS), (end - SMEAR_MS, end))]
    _check(words, words_file, edges, clips)

    clip_of = {form: index for index, form in enumerate(recordings)}
    narration = known or Narration(story=story, voice=voice)
    narration.input_hash = input_hash
    narration.duration_ms, narration.timings = sound.length_ms(whole.samples, whole.rate), timings
    narration.words = {
        "duration_ms": sound.length_ms(words.samples, words.rate),
        "clips": clips,
        "sentences": [[clip_of[form] for form in audio.pronunciations] for audio in audios],
    }
    folder = f"stories/{story.public_id}/{voice.code}"
    narration.file.save(f"{folder}/story.m4a", ContentFile(story_file), save=False)
    narration.words_file.save(f"{folder}/words.m4a", ContentFile(words_file), save=False)
    narration.save()
    return narration


def join(parts: list[Part], gaps: list[int], lead_in: int, tail: int) -> Joined:
    """One sound with the given silences between its parts."""
    if len({part.rate for part in parts}) != 1:
        raise AssemblyError("The parts have different sample rates.")
    rate = parts[0].rate
    samples, places = bytearray(sound.silence(lead_in, rate)), []
    for part, gap in zip(parts, [*gaps, tail], strict=True):
        places.append(sound.length_ms(samples, rate))
        samples += part.samples + sound.silence(gap, rate)
    return Joined(bytes(samples), rate, places)


def words_per_minute(story: Story, narration: Narration) -> int:
    return round(story.word_count * 60_000 / narration.duration_ms)


def _part(record: SentenceAudio | WordRecording) -> Part:
    with record.file.open("rb") as file:
        return Part(*sound.from_wav(file.read()))


def _numbered(audios: list[SentenceAudio], places: list[int]) -> list[tuple[int, tuple[SentenceAudio, int]]]:
    return list(enumerate(zip(audios, places, strict=True)))


def _moved(index: int, times: list[list[int]], by: int) -> dict:
    tokens = [[word, start + by, end + by] for word, start, end in times]
    return {"index": index, "start_ms": tokens[0][1], "end_ms": tokens[-1][2], "tokens": tokens}


def _silences(timings: list[dict], whole: Joined) -> list[tuple[int, int]]:
    """Where nothing may be heard: before, between and after the sentences. What a trimmed sentence has at its ends
    is no silence but only very soft, so it does not count."""
    starts = [entry["start_ms"] for entry in timings] + [sound.length_ms(whole.samples, whole.rate)]
    ends = [-sound.KEEP_TAIL_MS] + [entry["end_ms"] for entry in timings]
    after, before = sound.KEEP_TAIL_MS + SMEAR_MS, sound.KEEP_HEAD_MS + SMEAR_MS
    return [(end + after, start - before) for end, start in zip(ends, starts, strict=True)]


def _check(joined: Joined, encoded: bytes, silent: list[tuple[int, int]], sounding: list[tuple[int, int]]) -> None:
    """Listen to the finished file the way a player does: is everything where the times say it is?"""
    heard = sound.from_m4a(encoded)
    lengths = sound.length_ms(joined.samples, joined.rate), sound.length_ms(heard, sound.OUTPUT_RATE)
    if abs(lengths[0] - lengths[1]) > MAX_DIFFERENCE_MS:
        raise AssemblyError(f"The file is {lengths[1]} ms long and not {lengths[0]}.")
    loud = sound.loud_windows(heard, sound.OUTPUT_RATE)

    def is_heard(start: int, end: int) -> bool:
        return any(loud[-(-start // sound.WINDOW_MS) : end // sound.WINDOW_MS])

    for start, end in silent:
        if is_heard(start, end):
            raise AssemblyError(f"There is a sound between {start} and {end} ms, where silence belongs.")
    for start, end in sounding:
        if not is_heard(start, end):
            raise AssemblyError(f"Nothing is heard between {start} and {end} ms.")


def _hash(paragraphs: list[int], audios: list[SentenceAudio], recordings: list[WordRecording]) -> str:
    values = [
        *(VERSION, LEAD_IN_MS, SENTENCE_GAP_MS, PARAGRAPH_GAP_MS, TAIL_MS, WORD_GAP_MS, CLIP_MARGIN_MS),
        *(sound.STORY_LOUDNESS, sound.STORY_PEAK, sound.OUTPUT_RATE, sound.BITRATE, paragraphs),
        *([audio.input_hash for audio in audios], [recording.input_hash for recording in recordings]),
    ]
    return hashlib.sha256(json.dumps(values).encode()).hexdigest()


def _run(context: Context) -> None:
    story = context.job.story
    for voice in required_voices(story):
        context.beat()
        narration = assemble_story(story, voice)
        speed = words_per_minute(story, narration)
        warning = "" if SLOWEST <= speed <= FASTEST else " (alışılmışın dışında)"
        context.log(f"{voice}: {narration.duration_ms / 1000:.0f} sn, dakikada {speed} kelime{warning}")
    delete_unused_files(story)


def _inputs(job: Job) -> object:
    story = job.story
    audios = SentenceAudio.objects.filter(sentence__story=story, voice__in=required_voices(story))
    return [
        VERSION,
        list(story.sentences.values_list("paragraph_index", flat=True)),
        [list(row) for row in audios.order_by("voice", "sentence__index").values_list("voice__code", "input_hash")],
    ]


STEP = Step("assemble", _run, _inputs)
