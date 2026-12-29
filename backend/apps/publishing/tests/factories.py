"""A course that can be published, with invented languages and sounds that are only bytes."""

from django.core.files.base import ContentFile

from apps.assessment.models import QuestionText, VocabItem
from apps.assessment.tests.factories import make_question
from apps.audio.models import Narration, Voice
from apps.audio.tests.factories import make_voice
from apps.content.models import (
    Chunk,
    ChunkGloss,
    SentenceNote,
    SentenceTranslation,
    Story,
    StoryText,
    TokenGloss,
)
from apps.content.services import replace_chunks, replace_sentences
from apps.content.tests.factories import make_draft, make_story
from apps.curriculum.models import Course, LevelText, Lexeme, LexemeGloss, Unit, UnitText
from apps.curriculum.tests.factories import make_language, make_level, make_unit
from apps.publishing.models import Release


def make_course(**values) -> Course:
    language = make_language()
    defaults = {"code": language.code, "learning_language": language, "title": "Course", "is_published": True}
    return Course.objects.create(**{**defaults, "support_language": make_language(), **values})


def make_release(course: Course, version: int, **values) -> Release:
    defaults = {"manifest_path": f"v1/{version}.json", "manifest_hash": "0" * 64, "manifest": {"version": version}}
    return Release.objects.create(course=course, version=version, **{**defaults, **values})


def make_course_unit(course: Course, **values) -> Unit:
    """A published unit in a level of its own; the course gets its voice with the first one."""
    level = make_level(language=course.learning_language)
    LevelText.objects.create(level=level, language=course.support_language, title="Başlangıç", description="Kısa.")
    unit = make_unit(level=level, **{"is_published": True, **values})
    UnitText.objects.create(unit=unit, language=course.support_language, title="Yeni şehir", summary="Taşınır.")
    if not course.learning_language.voices.exists():
        make_voice(language=course.learning_language, is_default=True)
    return unit


def make_ready_story(course: Course, unit: Unit, order: int = 1, status: str = Story.Status.APPROVED) -> Story:
    """A story with everything a package needs: words, meanings, a chunk, a note, questions and sounds."""
    support = course.support_language
    story = make_story(unit=unit, order=order)
    StoryText.objects.create(story=story, language=support, title="Yanlış otobüs")
    drafts = [make_draft("Deniz gets on the bus."), make_draft("The bus stops.", 1)]
    for draft in drafts:
        for token in draft.tokens:
            if token.text == "Deniz":
                token.lemma, token.pos = "Deniz", "PROPN"
            else:
                token.lexeme, _ = Lexeme.objects.get_or_create(
                    language=course.learning_language, lemma=token.lemma, pos=token.pos, defaults={"level": unit.level}
                )
                LexemeGloss.objects.get_or_create(
                    lexeme=token.lexeme, language=support, defaults={"gloss": f"genel {token.lemma}"}
                )
    replace_sentences(story, drafts)
    first, second = story.sentences.all()
    replace_chunks(first, [Chunk(start_token=1, end_token=2, kind=Chunk.Kind.PHRASAL_VERB)])
    ChunkGloss.objects.create(chunk=first.chunks.get(), language=support, gloss="binmek")
    SentenceNote.objects.create(sentence=second, language=support, text="Geniş zaman.")
    for sentence in (first, second):
        SentenceTranslation.objects.create(sentence=sentence, language=support, text=f"Çeviri {sentence.index}")
        for token in sentence.tokens.all():
            TokenGloss.objects.create(token=token, language=support, gloss=f"anlam {token.text}")
    question = make_question(story)
    question.save()
    QuestionText.objects.create(
        question=question,
        language=support,
        prompt="Deniz nerede?",
        options=["Otobüste", "Evde", "Dükkânda"],
        explanation="İlk cümle.",
    )
    VocabItem.objects.create(
        story=story,
        language=support,
        index=0,
        sentence_index=0,
        token_index=4,
        options=["otobüs", "bilet", "durak"],
        answer=0,
    )
    for voice in Voice.objects.filter(language=course.learning_language, is_active=True):
        make_narration(story, voice)
    Story.objects.filter(pk=story.pk).update(status=status)
    story.refresh_from_db()
    return story


def make_narration(story: Story, voice: Voice) -> Narration:
    """Every word lasts 100 ms; words that are written the same share a recording."""
    timings, recordings, clip_of, time = [], [], {}, 0
    for sentence in story.sentences.all():
        time += 200
        words = []
        clips = []
        for token in sentence.tokens.all():
            words.append([token.index, time, time + 100])
            time += 100
            clips.append(clip_of.setdefault(token.text.lower(), len(clip_of)))
        timings.append({"index": sentence.index, "start_ms": words[0][1], "end_ms": time, "tokens": words})
        recordings.append(clips)
    spans = [[number * 500, number * 500 + 300] for number in range(len(clip_of))]
    narration = Narration(
        story=story,
        voice=voice,
        duration_ms=time + 400,
        timings=timings,
        words={"duration_ms": len(spans) * 500, "clips": spans, "sentences": recordings},
        input_hash="0" * 64,
    )
    narration.file.save("story.m4a", ContentFile(f"sound of {story.public_id} by {voice}".encode()), save=False)
    narration.words_file.save("words.m4a", ContentFile(f"words of {story.public_id} by {voice}".encode()), save=False)
    narration.save()
    return narration
