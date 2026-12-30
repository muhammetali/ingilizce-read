from apps.content.models import Story

from .models import Voice


def required_voices(story: Story) -> list[Voice]:
    """The voices a story must have before anyone can read it."""
    return list(Voice.objects.filter(language=story.language, is_active=True))
