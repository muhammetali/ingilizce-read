"""Changes to voices and their files that other apps and commands may ask for."""

import json
from pathlib import Path

from django.db import transaction

from apps.content.models import Story
from apps.core.storage import work_storage
from apps.curriculum.models import Language

from .models import Narration, SentenceAudio, Voice

SEED_FILE = Path(__file__).parent / "seed" / "voices.json"


@transaction.atomic
def seed_voices(file: Path = SEED_FILE) -> int:
    """Add the voices that the database lacks. Afterwards the panel is the place to change them."""
    added = 0
    for entry in json.loads(file.read_text(encoding="utf-8")):
        if Voice.objects.filter(code=entry["code"]).exists():
            continue
        language = Language.objects.get(code=entry.pop("language"))
        entry["is_default"] &= not language.voices.filter(is_default=True).exists()
        voice = Voice(language=language, **entry)
        voice.full_clean()
        voice.save()
        added += 1
    return added


def delete_unused_files(story: Story) -> None:
    """Delete the sounds of the story that no record names any more: all of them once the story is deleted."""
    storage, folder = work_storage(), f"stories/{story.public_id}"
    used = set(SentenceAudio.objects.filter(sentence__story__public_id=story.public_id).values_list("file", flat=True))
    for names in Narration.objects.filter(story__public_id=story.public_id).values_list("file", "words_file"):
        used.update(names)
    if not storage.exists(folder):
        return
    for voice in storage.listdir(folder)[0]:
        for name in storage.listdir(f"{folder}/{voice}")[1]:
            if (path := f"{folder}/{voice}/{name}") not in used:
                storage.delete(path)
    if not used:
        for voice in storage.listdir(folder)[0]:
            storage.delete(f"{folder}/{voice}")
        storage.delete(folder)
