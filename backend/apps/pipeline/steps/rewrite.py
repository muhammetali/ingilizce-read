"""One sentence that a person has written anew: its text and its words. The next steps explain and speak it."""

from django.conf import settings

from apps.content.models import Sentence
from apps.content.services import replace_sentence
from apps.pipeline.cutting import cut_words
from apps.pipeline.models import Job
from apps.pipeline.providers import parser
from apps.pipeline.providers.base import Parser

from .base import Context, Step


def rewrite_sentence(sentence: Sentence, text: str, parser: Parser) -> None:
    (cut,) = cut_words([text], sentence.story.language, parser)
    replace_sentence(sentence, cut.text, cut.tokens)


def _run(context: Context) -> None:
    job = context.job
    rewrite_sentence(job.story.sentences.get(index=job.payload["sentence"]), job.payload["text"], parser())


def _inputs(job: Job) -> object:
    return [settings.PARSER_PROVIDER, job.payload]


STEP = Step("rewrite", _run, _inputs)
