from apps.assessment.models import Question
from apps.content.models import Story


def make_question(story: Story, **values) -> Question:
    defaults = {
        "index": 0,
        "kind": Question.Kind.MCQ,
        "prompt": "Where is Deniz?",
        "options": ["On a bus", "At home", "In a shop"],
        "answer": 0,
        "evidence_sentence": 0,
    }
    return Question(story=story, **{**defaults, **values})
