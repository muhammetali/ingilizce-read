"""spaCy. Its models are part of the image of the worker; nothing is downloaded while it runs."""

from collections.abc import Sequence
from functools import cache

import spacy

from apps.pipeline.language.rules import rules_of

from .base import ParsedToken, ProviderMisconfigured


class SpacyParser:
    def parse(self, texts: Sequence[str], language_code: str) -> list[list[ParsedToken]]:
        return [
            [
                ParsedToken(
                    start=token.idx,
                    end=token.idx + len(token.text),
                    text=token.text,
                    lemma=token.lemma_,
                    pos=token.pos_,
                    tag=token.tag_,
                    dep=token.dep_,
                    head=token.head.i,
                    features=token.morph.to_dict(),
                )
                for token in document
            ]
            for document in _model(rules_of(language_code).parser_model).pipe(texts)
        ]


@cache
def _model(name: str) -> spacy.Language:
    try:
        return spacy.load(name)
    except OSError as error:
        raise ProviderMisconfigured(f"The language model {name} is not installed.") from error
