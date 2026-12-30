"""English structures, by the tags of spaCy's small model (Penn Treebank tags, ClearNLP dependencies)."""

from collections.abc import Iterator, Sequence

from apps.pipeline.providers.base import ParsedToken

from .grammar import GrammarUse

_PRESENT = {"VBP", "VBZ"}
_PAST = "VBD"
_HELPING = {"aux", "auxpass"}
_COMPARING = {"JJR", "JJS", "RBR", "RBS"}
_DEGREES = {"more", "most", "less", "least"}
_QUESTION_VERBS = {"ask", "wonder", "know", "see", "check"}
"""After these, "if" opens no condition: "She asks if the bus is late."."""
_MODALS = {
    "will": "will-future",
    "must": "obligation-advice",
    "should": "obligation-advice",
    "may": "modals-deduction",
    "might": "modals-deduction",
    "could": "modals-deduction",
}


def find(parsed: Sequence[ParsedToken]) -> list[GrammarUse]:
    sentence = _Sentence(parsed)
    return [
        use
        for index in range(len(parsed))
        for look in (_tense, _passive, _modal, _have_to, _comparison, _condition, _relative_clause)
        for use in look(sentence, index)
    ]


class _Sentence:
    def __init__(self, tokens: Sequence[ParsedToken]) -> None:
        self.tokens = tokens

    def children(self, index: int, *deps: str) -> list[int]:
        return [i for i, token in enumerate(self.tokens) if token.head == index != i and token.dep in deps]

    def helpers(self, index: int) -> list[ParsedToken]:
        """The verbs that help this one, without the "to" of an infinitive."""
        return [self.tokens[i] for i in self.children(index, *_HELPING) if self.tokens[i].tag != "TO"]

    def leads_to_infinitive(self, index: int) -> bool:
        """Whether "to" and a verb follow: "have to go", "is going to rain"."""
        return any(
            self.tokens[verb].tag == "VB" and any(self.tokens[i].tag == "TO" for i in self.children(verb, "aux"))
            for verb in self.children(index, "xcomp")
        )


def _tense(sentence: _Sentence, index: int) -> Iterator[GrammarUse]:
    verb = sentence.tokens[index]
    if verb.pos not in {"VERB", "AUX"} or verb.dep in _HELPING:
        return
    helpers = sentence.helpers(index)
    words = " ".join(token.text for token in (*helpers, verb))
    have = next((helper for helper in helpers if helper.lemma == "have"), None)
    be = next((helper for helper in helpers if helper.lemma == "be"), None)
    finite = helpers[0] if helpers else verb

    if have and have.tag in _PRESENT:
        if verb.lemma == "get":
            yield GrammarUse("have-got", words)
        elif verb.tag == "VBG":
            yield GrammarUse("present-perfect-continuous", words)
        else:
            yield GrammarUse("present-perfect-basic", words)
    elif have and have.tag == _PAST:
        yield GrammarUse("past-perfect", words)
    elif have and finite.tag == "MD":
        yield GrammarUse("past-modals", words)
    elif be and verb.tag == "VBG" and verb.lemma == "go" and sentence.leads_to_infinitive(index):
        yield GrammarUse("going-to", f"{words} to")
    elif be and verb.tag == "VBG" and be.tag in {*_PRESENT, _PAST}:
        yield GrammarUse("past-continuous" if be.tag == _PAST else "present-continuous", words)
    elif finite.tag == _PAST and finite is verb and verb.lemma == "use" and sentence.leads_to_infinitive(index):
        yield GrammarUse("used-to", f"{words} to")
    elif finite.tag == _PAST:
        yield GrammarUse("be-past" if finite.lemma == "be" else "past-simple", words)


def _passive(sentence: _Sentence, index: int) -> Iterator[GrammarUse]:
    helpers = [sentence.tokens[i] for i in sentence.children(index, "auxpass")]
    if be := next((helper for helper in helpers if helper.lemma == "be"), None):
        # "The door is closed" tells a state more often than what somebody does.
        is_state = be.tag in _PRESENT and not sentence.children(index, "agent")
        yield GrammarUse("passive-simple", f"{be.text} {sentence.tokens[index].text}", is_certain=not is_state)


def _modal(sentence: _Sentence, index: int) -> Iterator[GrammarUse]:
    modal = sentence.tokens[index]
    if modal.tag != "MD" or modal.lemma not in _MODALS:
        return
    verb = sentence.tokens[modal.head]
    topic = _MODALS[modal.lemma]
    is_guess = topic == "modals-deduction"
    # "May I sit here?" and "Could you help me?" are polite, "She could swim" is the past of "can".
    asks = any(subject > index for subject in sentence.children(modal.head, "nsubj", "nsubjpass"))
    is_ability = modal.lemma == "could" and verb.lemma not in {"be", "have"}
    yield GrammarUse(topic, f"{modal.text} {verb.text}", is_certain=not (is_guess and (asks or is_ability)))


def _have_to(sentence: _Sentence, index: int) -> Iterator[GrammarUse]:
    verb = sentence.tokens[index]
    if verb.lemma == "have" and verb.dep not in _HELPING and sentence.leads_to_infinitive(index):
        yield GrammarUse("obligation-advice", f"{verb.text} to")


def _comparison(sentence: _Sentence, index: int) -> Iterator[GrammarUse]:
    word = sentence.tokens[index]
    if word.tag not in _COMPARING:
        return
    compared = sentence.tokens[word.head]
    if word.text.lower() not in _DEGREES:
        yield GrammarUse("comparatives-superlatives", word.text, is_certain=False)
    elif compared.pos in {"ADJ", "ADV"}:  # not "more tea"
        yield GrammarUse("comparatives-superlatives", f"{word.text} {compared.text}", is_certain=False)


def _condition(sentence: _Sentence, index: int) -> Iterator[GrammarUse]:
    word = sentence.tokens[index]
    if word.lemma != "if" or word.dep != "mark":
        return
    clause = sentence.tokens[word.head]
    main = sentence.tokens[clause.head]
    if main.lemma in _QUESTION_VERBS and clause.head < index:
        return
    words = f"{word.text} ... {clause.text}"
    if any(helper.lemma == "have" and helper.tag == _PAST for helper in sentence.helpers(word.head)):
        yield GrammarUse("third-conditional", words)
    elif any(helper.lemma == "would" for helper in sentence.helpers(clause.head)):
        yield GrammarUse("second-conditional", words)
    else:
        yield GrammarUse("first-conditional", words)


def _relative_clause(sentence: _Sentence, index: int) -> Iterator[GrammarUse]:
    verb = sentence.tokens[index]
    if verb.dep == "relcl" and not any(sentence.tokens[i].tag == "TO" for i in sentence.children(index, "aux")):
        yield GrammarUse("relative-clauses-defining", f"{sentence.tokens[verb.head].text} ... {verb.text}", False)
