"""What the prompts say about grammar. The curriculum decides."""

from collections.abc import Iterable

from apps.content.models import Story
from apps.curriculum.models import GrammarTopic


def allowed_grammar(story: Story) -> str:
    level = story.unit.level
    return _titles(level.language.grammar_topics.filter(intro_level__order__lte=level.order))


def forbidden_grammar(story: Story) -> str:
    level = story.unit.level
    return _titles(level.language.grammar_topics.filter(intro_level__order__gt=level.order))


def _titles(topics: Iterable[GrammarTopic]) -> str:
    return "; ".join(topic.title for topic in topics) or "none"
