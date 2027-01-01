import json
from copy import deepcopy
from pathlib import PurePosixPath

import pytest
from django.core.files.base import ContentFile
from django.db import connection
from django.test.utils import CaptureQueriesContext
from pydantic import ValidationError

from apps.assessment.models import QuestionText
from apps.audio.models import Voice
from apps.audio.tests.factories import make_voice
from apps.content.models import ChunkGloss, Sentence, SentenceTranslation, StoryText, TokenGloss
from apps.curriculum.models import Lexeme, LexemeGloss
from apps.curriculum.tests.factories import make_level
from apps.publishing import schemas
from apps.publishing.files import canonical_json, sha256
from apps.publishing.packages import PackageError, build_story, check_layers

from .factories import make_course, make_course_unit, make_ready_story

pytestmark = pytest.mark.django_db


@pytest.fixture
def course():
    return make_course()


@pytest.fixture
def story(course):
    return make_ready_story(course, make_course_unit(course))


def build(story, course):
    voices = Voice.objects.filter(language=course.learning_language, is_active=True)
    return build_story(story, course.support_language, list(voices))


def files(package):
    """The hash of each file by its kind, such as `words.m4a`. The test course has one voice."""
    paths = {file: PurePosixPath(file.path) for file in package.files}
    return {path.name.split("-")[0] + path.suffix: file.ref.sha256 for file, path in paths.items()}


def test_the_base_layer_holds_the_story(story, course):
    base = json.loads(build(story, course).base_file.data)
    assert base["schema"] == 1
    assert base["paragraphs"] == [[0], [1]]
    first = base["sentences"][0]
    assert first["text"] == "Deniz gets on the bus."
    assert first["tokens"][0] == {"index": 0, "start": 0, "end": 5, "lemma": "Deniz", "pos": "PROPN", "lexeme": None}
    assert first["tokens"][4]["lexeme"] == "bus|NOUN"
    assert first["chunks"] == [{"index": 0, "start_token": 1, "end_token": 2, "kind": "phrasal_verb"}]
    assert base["lexemes"].keys() == {"gets|NOUN", "on|NOUN", "the|NOUN", "bus|NOUN", "stops|NOUN"}
    assert base["lexemes"]["bus|NOUN"]["level"] == story.unit.level.code
    assert base["questions"][0]["answer"] == 0


def test_the_other_layers_name_the_base_layer_and_their_sound(story, course):
    package = build(story, course)
    narration = package.narrations[0]
    base_hash = package.base_file.ref.sha256[:16]
    assert {package.support.base_hash, narration.timings.base_hash, narration.words.base_hash} == {base_hash}
    assert narration.timings.audio_hash == narration.audio_file.ref.sha256[:16]
    assert narration.words.audio_hash == narration.words_audio_file.ref.sha256[:16]
    support = json.loads(package.support_file.data)
    assert support["sentences"][0]["chunks"] == [{"index": 0, "gloss": "binmek", "note": None}]
    assert [sentence["note"] for sentence in support["sentences"]] == [None, "Geniş zaman."]
    assert [item["index"] for item in support["vocab_items"]] == [0, 1, 2]
    first = support["vocab_items"][0]
    word = json.loads(package.base_file.data)["sentences"][first["sentence_index"]]["tokens"][first["token_index"]]
    assert first["options"][first["answer"]] == f"anlam {word['lemma']}"


def test_the_name_of_a_file_is_its_hash(story, course):
    for file in build(story, course).files:
        assert file.path.startswith(f"v1/stories/{story.public_id}/")
        assert file.path.rsplit("-", 1)[1].split(".")[0] == sha256(file.data)[:16]


def test_json_is_written_in_one_way(story, course):
    data = build(story, course).support_file.data
    assert data == json.dumps(json.loads(data), sort_keys=True, separators=(",", ":"), ensure_ascii=False).encode()
    assert "Yanlış otobüs".encode() in data


def test_the_same_data_gives_the_same_files(story, course):
    assert [file.data for file in build(story, course).files] == [file.data for file in build(story, course).files]


def rename(story, course):
    StoryText.objects.filter(story=story).update(title="Başka")


def correct_a_meaning(story, course):
    TokenGloss.objects.filter(token__sentence__story=story, token__index=1).update(gloss="biner")


def record_the_story_again(story, course):
    story.narrations.get().file.save("story.m4a", ContentFile(b"another sound"))


def record_the_words_again(story, course):
    story.narrations.get().words_file.save("words.m4a", ContentFile(b"other words"))


def move_a_word_in_time(story, course):
    narration = story.narrations.get()
    narration.timings[0]["tokens"][0][1] += 5
    narration.timings[0]["start_ms"] += 5
    narration.save()


def change_the_text(story, course):
    Sentence.objects.filter(story=story, index=0).update(text="Deniz gets on the bus!")


@pytest.mark.parametrize(
    ("change", "changed"),
    [
        (rename, {"support.json"}),
        (correct_a_meaning, {"support.json"}),
        (record_the_story_again, {"audio.m4a", "timings.json"}),
        (record_the_words_again, {"words.m4a", "words.json"}),
        (move_a_word_in_time, {"timings.json"}),
        (change_the_text, {"base.json", "support.json", "timings.json", "words.json"}),
    ],
    ids=lambda value: getattr(value, "__name__", ""),
)
def test_a_change_gives_new_names_only_to_the_files_it_touches(story, course, change, changed):
    before = files(build(story, course))
    change(story, course)
    after = files(build(story, course))
    assert len(before) == 6
    assert {name for name in before if before[name] != after[name]} == changed


@pytest.mark.parametrize(
    ("model", "owner", "reason"),
    [
        (StoryText, "story", "1 hikâye başlığı"),
        (SentenceTranslation, "sentence__story", "2 cümle çevirisi"),
        (TokenGloss, "token__sentence__story", "8 kelime anlamı"),
        (ChunkGloss, "chunk__sentence__story", "1 öbek anlamı"),
        (QuestionText, "question__story", "1 soru metni"),
    ],
)
def test_a_story_with_a_missing_explanation_is_refused(story, course, model, owner, reason):
    model.objects.filter(**{owner: story}).delete()
    with pytest.raises(PackageError, match=reason):
        build(story, course)


def test_a_dictionary_word_without_a_meaning_is_refused(story, course):
    LexemeGloss.objects.filter(lexeme__lemma="bus").delete()
    with pytest.raises(PackageError, match="1 sözcük anlamı"):
        build(story, course)


def test_a_story_without_a_text_is_refused(story, course):
    story.sentences.all().delete()
    with pytest.raises(PackageError, match="metni yok"):
        build(story, course)


def test_a_story_that_a_voice_has_not_read_is_refused(story, course):
    voice = make_voice(language=course.learning_language)
    with pytest.raises(PackageError, match=f"{voice} sesi eksik"):
        build(story, course)


def test_a_lost_sound_file_is_named(story, course):
    file = story.narrations.get().file
    file.storage.delete(file.name)
    with pytest.raises(PackageError, match="dosyası bulunamadı"):
        build(story, course)


def test_a_sound_file_with_nothing_in_it_is_named(story, course):
    file = story.narrations.get().words_file
    with file.storage.open(file.name, "wb"):
        pass
    with pytest.raises(PackageError, match=f"dosyası boş: {file.name}"):
        build(story, course)


def test_a_sound_is_read_where_it_lies_and_not_carried_along(story, course):
    """It is opened for its hash when the package is built, and again by whoever publishes it."""
    narration = story.narrations.get()
    package = build(story, course)
    sound = package.narrations[0].audio_file
    with narration.file.storage.open(narration.file.name, "rb") as source:
        expected = source.read()
    assert (sound.ref.sha256, sound.ref.bytes) == (sha256(expected), len(expected))
    with sound.open() as first, sound.open() as second:
        assert first is not second
        assert first.read(2) + first.read() == second.read() == expected
    assert not any(isinstance(value, bytes) for value in vars(sound).values())


def test_a_sound_of_an_older_text_is_refused(story, course):
    narration = story.narrations.get()
    del narration.timings[1]["tokens"][2]
    narration.timings[1]["end_ms"] -= 100
    narration.save()
    with pytest.raises(PackageError, match="birbirini tutmuyor: zamanların kelimeleri"):
        build(story, course)


def test_contents_that_break_a_rule_are_refused_with_the_place(story, course):
    narration = story.narrations.get()
    narration.duration_ms = 1
    narration.save()
    with pytest.raises(PackageError, match=r"Timings.*after the sound"):
        build(story, course)


def test_a_question_about_a_word_that_does_not_exist_is_refused(story, course):
    package = build(story, course)
    package.support.vocab_items[0].token_index = 5
    with pytest.raises(PackageError, match="kelime sorularının kelimeleri"):
        check_layers(package.base, package.support, package.narrations[0].timings, package.narrations[0].words)


def test_new_words_are_the_taught_ones_and_those_above_the_level(story, course):
    higher = make_level(language=course.learning_language, order=story.unit.level.order + 1)
    words = {lexeme.lemma: lexeme for lexeme in Lexeme.objects.filter(language=course.learning_language)}
    story.target_lexemes.add(words["stops"], Lexeme.objects.create(language=words["bus"].language, lemma="x", pos="X"))
    Lexeme.objects.filter(pk=words["on"].pk).update(level=higher)
    Lexeme.objects.filter(pk=words["the"].pk).update(level=None)
    assert build(story, course).new_lexemes == ["on|NOUN", "stops|NOUN"]


def test_longer_stories_do_not_need_more_queries(story, course, django_assert_num_queries):
    with CaptureQueriesContext(connection) as short_story:
        build(story, course)
    sentence = story.sentences.get(index=1)
    tokens = list(sentence.tokens.all())
    for index in (2, 3, 4):
        copy = Sentence.objects.create(story=story, index=index, paragraph_index=1, text=sentence.text)
        SentenceTranslation.objects.create(sentence=copy, language=course.support_language, text="Çeviri")
        for token in tokens:
            token.pk, token.sentence, token._state.adding = None, copy, True
            token.save()
            TokenGloss.objects.create(token=token, language=course.support_language, gloss="anlam")
    narration = story.narrations.get()
    end = narration.timings[1]["end_ms"]
    for index in (2, 3, 4):
        words = [[number, end + number * 100, end + number * 100 + 100] for number in range(3)]
        end = words[-1][2]
        narration.timings.append({"index": index, "start_ms": words[0][1], "end_ms": end, "tokens": words})
        narration.words["sentences"].append(narration.words["sentences"][1])
    narration.duration_ms = end
    narration.save()
    with django_assert_num_queries(len(short_story)):
        assert len(build(story, course).base.sentences) == 5


BROKEN = {
    "a paragraph is lost": ("base", lambda d: d["paragraphs"].pop()),
    "words overlap": ("base", lambda d: d["sentences"][0]["tokens"][1].update(start=4)),
    "words are misnumbered": ("base", lambda d: d["sentences"][0]["tokens"][1].update(index=5)),
    "a word leaves its sentence": ("base", lambda d: d["sentences"][0]["tokens"][4].update(end=99)),
    "a chunk leaves its sentence": ("base", lambda d: d["sentences"][0]["chunks"][0].update(end_token=5)),
    "a word names no lexeme": ("base", lambda d: d["lexemes"].pop("bus|NOUN")),
    "the answer is no option": ("base", lambda d: d["questions"][0].update(answer=3)),
    "the evidence is no sentence": ("base", lambda d: d["questions"][0].update(evidence_sentence=2)),
    "a kind is unknown": ("base", lambda d: d["sentences"][0]["chunks"][0].update(kind="song")),
    "a field is unknown": ("base", lambda d: d.update(colour="blue")),
    "a meaning is empty": ("support", lambda d: d["sentences"][0]["tokens"][0].update(gloss="")),
    "a hash is no hash": ("support", lambda d: d.update(base_hash="abc")),
    "word times overlap": ("timings", lambda d: d["sentences"][0]["tokens"][1].__setitem__(1, 0)),
    "a sentence starts before its words": ("timings", lambda d: d["sentences"][0].update(start_ms=0)),
    "words outlast the sound": ("timings", lambda d: d.update(duration_ms=5)),
    "recordings touch": ("words", lambda d: d["clips"][0].__setitem__(1, 500)),
    "a recording does not exist": ("words", lambda d: d["sentences"][0].__setitem__(0, 99)),
}


@pytest.mark.parametrize("case", BROKEN)
def test_a_layer_that_contradicts_itself_is_refused(story, course, case):
    package = build(story, course)
    narration = package.narrations[0]
    layers = {
        "base": package.base,
        "support": package.support,
        "timings": narration.timings,
        "words": narration.words,
    }
    name, damage = BROKEN[case]
    layer = layers[name]
    data = json.loads(canonical_json(layer))
    assert type(layer).model_validate(deepcopy(data)) == layer
    damage(data)
    with pytest.raises(ValidationError):
        type(layer).model_validate(data)


def test_a_document_names_its_schema():
    assert schemas.CourseIndex(courses=[]).model_dump() == {"schema": 1, "courses": []}
