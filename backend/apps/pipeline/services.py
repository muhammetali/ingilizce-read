"""What the panel and the worker may ask of the production line."""

from django.contrib.auth.base_user import AbstractBaseUser
from django.core.exceptions import ValidationError
from django.db import transaction
from django.db.models import QuerySet

from apps.audio.selectors import required_voices
from apps.content.models import Sentence, Story, Token
from apps.content.services import change_status, check_open
from apps.curriculum.models import Course
from apps.curriculum.selectors import support_languages
from apps.publishing.services import PackageError, build_story

from . import queue
from .cutting import link_words
from .language.sentences import split_sentences
from .language.text import normalize_text
from .language.tokenize import tokenize
from .lexemes import forget_unused
from .models import Job, ValidationReport
from .steps.annotate import ExplainingLanguageError, explaining_language
from .steps.assemble import is_assembled
from .steps.check import open_errors, text_hash
from .steps.speak import unspoken

type User = AbstractBaseUser | None


@transaction.atomic
def start_production(story: Story, user: User = None) -> Job:
    """Have the worker write, explain and speak the story. A text that is there already will be replaced."""
    check_open(story)
    _check_one_course(story)
    if not story.brief.strip():
        raise ValidationError(f"“{story}” hikâyesinin konu notu boş; model ne yazacağını bilemez.")
    return queue.enqueue(Job.Kind.PRODUCE_STORY, story, created_by=user)


@transaction.atomic
def start_rewriting(sentence: Sentence, text: str, user: User = None) -> Job:
    """Put another text in place of a sentence. The worker cuts, explains and speaks it; the others stay."""
    story = sentence.story
    check_open(story)
    _check_one_course(story)
    text, code = normalize_text(text), story.language.code
    if text == sentence.text:
        raise ValidationError("Cümle değişmedi.")
    if not tokenize(text, code):
        raise ValidationError("Cümlede kelime yok.")
    if len(split_sentences(text, code, story.unit.level.max_sentence_words)) != 1:
        raise ValidationError("Bu bir cümleden uzun; her cümle kendi yerinde düzeltilir.")
    payload = {"sentence": sentence.index, "text": text}
    return queue.enqueue(Job.Kind.REWRITE_SENTENCE, story, payload=payload, created_by=user)


@transaction.atomic
def start_speaking(story: Story, user: User = None) -> Job:
    """Speak what has no sound yet or was corrected, and put the story together again."""
    check_open(story)
    return queue.enqueue(Job.Kind.SYNTHESIZE_STORY, story, created_by=user)


@transaction.atomic
def start_checking(story: Story, user: User = None) -> Job:
    check_open(story)
    return queue.enqueue(Job.Kind.CHECK_STORY, story, created_by=user)


@transaction.atomic
def start_publishing(course: Course, notes: str = "", user: User = None) -> Job:
    """Have the worker publish every approved story of the course."""
    return queue.enqueue(Job.Kind.PUBLISH_COURSE, course=course, payload={"notes": notes}, created_by=user)


def check_free(story: Story) -> None:
    """Refuses a correction by hand while the worker has the story, which it does not get until the transaction ends."""
    queue.check_free(story)


@transaction.atomic
def accept_error(report: ValidationReport, number: int, reason: ValidationReport.Acceptance | None) -> None:
    """Let an error of the newest report pass, or with None not any more. Later reports remember it."""
    check_open(report.story)
    if report != report.story.validation_reports.first():
        raise ValidationError("Bu arada yeni bir denetim yapıldı; sorunlara yeniden bakın.")
    if not 0 <= number < len(report.issues):
        raise ValidationError("Raporda böyle bir sorun yok.")
    report.issues[number]["accepted"] = reason
    report.passed = not open_errors(report.issues)
    report.save(update_fields=("issues", "passed", "updated_at"))


@transaction.atomic
def rename_word(token: Token) -> None:
    """Store a word whose base form or kind a reviewer has changed, with the dictionary word that goes with them.

    The word it was taken for before leaves the dictionary if this story was the only one that had it.
    """
    language = token.sentence.story.language
    link_words([token], language)
    token.save()
    forget_unused(language)


def _check_one_course(story: Story) -> None:
    """A second course for the language stops the explaining step: said here, before anything is written."""
    try:
        explaining_language(story)
    except ExplainingLanguageError as error:
        # A language without a course is not refused here: its job says so.
        if error.count:
            raise ValidationError(error.panel_text) from error


@transaction.atomic
def delete_stories(stories: QuerySet[Story]) -> None:
    """Delete stories for good. The words that only they had leave the dictionary with them."""
    languages = {story.language for story in stories.select_related("unit__level__language")}
    stories.delete()
    for language in languages:
        forget_unused(language)


def sound_problems(story: Story) -> list[str]:
    """Which sounds are missing, or were made before the last correction."""
    problems, voices = [], required_voices(story)
    if not voices:
        problems.append("Bu dilin etkin bir sesi yok.")
    for voice in voices:
        if waiting := unspoken(story, voice):
            problems.append(f"{len(waiting)} cümlenin {voice} sesi eksik ya da eski.")
        elif not is_assembled(story, voice):
            problems.append(f"Hikâyenin {voice} sesi eksik ya da eski.")
    return problems


def approval_problems(story: Story) -> list[str]:
    """Why the story cannot be approved yet, in words for the panel. Empty when it can."""
    if not story.sentences.exists():
        return ["Hikâyenin metni yok."]
    problems = []
    if job := story.jobs.filter(Job.HOLDING).first():
        problems.append(f"Bitmemiş bir iş var: {job}.")
    report = story.validation_reports.first()
    if report is None:
        problems.append("Hikâye henüz denetlenmedi.")
    elif report.input_hash != text_hash(story):
        problems.append("Hikâye son denetimden sonra değişti; yeniden denetleyin.")
    elif not report.passed:
        problems.append("Denetim raporunda açık hata var.")
    problems += sound_problems(story)
    # The last word has the code that will publish it. With the wrong sounds it has nothing new to say.
    return problems or _package_problems(story)


def _package_problems(story: Story) -> list[str]:
    languages = support_languages(story.language)
    if not languages:
        return ["Bu dilin kursu yok."]
    problems = []
    for language in languages:
        try:
            build_story(story, language, required_voices(story))
        except PackageError as error:
            problems.append(str(error))
    return problems


@transaction.atomic
def approve_story(story: Story) -> None:
    """Mark a story as ready to publish. The only way to approve one."""
    if problems := approval_problems(story):
        raise ValidationError(problems)
    change_status(story, Story.Status.APPROVED)
