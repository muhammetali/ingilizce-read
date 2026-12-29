from pipeline.validators import check_story, errors

RULES = {"min_words": 4, "max_words": 8, "max_sentence_words": 4, "max_avg_sentence_words": 3,
         "question_count": 1, "digits_allowed": False}


def base(*sentences):
    """Each sentence is a text whose words are separated by spaces; capital words are names."""
    result = []
    for index, text in enumerate(sentences):
        tokens = [{"lemma": w.strip(".!"), "pos": "PROPN" if w[:1].isupper() else "NOUN"} for w in text.split()]
        result.append({"index": index, "text": text, "tokens": tokens})
    return {"sentences": result}


def codes(problems):
    return sorted({problem.code for problem in problems})


def test_a_story_inside_the_limits_is_clean():
    assert check_story(base("a bus stops.", "the dog runs."), RULES) == []


def test_length_and_sentence_length_are_errors():
    problems = check_story(base("a b c d e f g h i."), RULES)
    assert codes(errors(problems)) == ["length", "sentence_length"]


def test_style_findings_are_warnings():
    problems = check_story(base("a b c 3.", "a b c 3."), RULES)
    assert codes(problems) == ["avg_sentence_length", "digits", "duplicate_sentence"]
    assert errors(problems) == []


def test_curly_quotes_are_an_error():
    assert "charset" in codes(check_story(base("a ’ b c."), RULES))


def test_too_many_names_is_a_warning():
    rules = {**RULES, "max_words": 20, "max_sentence_words": 20, "max_avg_sentence_words": 20}
    assert "proper_names" in codes(check_story(base("Al Bo Cy Di Ed Fa Gu."), rules))


def test_digits_are_allowed_at_higher_levels():
    assert check_story(base("a b 3 d."), {**RULES, "digits_allowed": True, "max_avg_sentence_words": 4}) == []
