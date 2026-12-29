from apps.content.models import Sentence, Story

from .models import Voice


def required_voices(story: Story) -> list[Voice]:
    """The voices a story must have before anyone can read it."""
    return list(Voice.objects.filter(language=story.language, is_active=True))


def silent_sentence_count(story: Story, voice: Voice) -> int:
    """How many sentences of the story this voice has not spoken yet."""
    return Sentence.objects.filter(story=story).exclude(audios__voice=voice).count()
