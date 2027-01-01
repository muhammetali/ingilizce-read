"""The review page: read, listen, correct, approve. All of it needs the right to change stories.

The page is always drawn here. Its script asks for the page again after a change and puts the new parts in place.
"""

from collections.abc import Callable

from django.contrib import admin, messages
from django.core.exceptions import PermissionDenied, ValidationError
from django.http import Http404, HttpRequest, HttpResponse
from django.shortcuts import get_object_or_404, redirect
from django.template.response import TemplateResponse
from django.urls import URLPattern, path, reverse
from django.views.decorators.http import require_GET, require_POST

from apps.assessment.word_questions import word_questions
from apps.content.models import Chunk, Story
from apps.content.services import OPEN_FOR_CHANGES, change_status
from apps.core.files import sound_response
from apps.curriculum.models import Language
from apps.curriculum.selectors import support_languages
from apps.pipeline.models import Job, ValidationReport
from apps.pipeline.services import (
    accept_error,
    approval_problems,
    approve_story,
    sound_problems,
    start_checking,
    start_rewriting,
    start_speaking,
)
from apps.pipeline.validators import Severity

from . import page
from .forms import ChecklistForm, SentenceTextForm
from .services import correction_forms, remove_phrase, save_corrections

Status = Story.Status
DECISIONS = {Status.APPROVED, Status.DRAFT, Status.IN_REVIEW}
"""What the page can make of a story. A publication publishes one, since that writes its files; the list archives."""
JOBS = {"speak": start_speaking, "check": start_checking}
SOUNDS = {"story": "file", "words": "words_file"}


def urls() -> list[URLPattern]:
    """The addresses below the one of the story."""

    def at(route: str, view: Callable, name: str) -> URLPattern:
        return path(
            f"<int:story_id>/review/{route}", admin.site.admin_view(_for_reviewers(view)), name=f"review_{name}"
        )

    return [
        at("", require_GET(review), "story"),
        at("sound/<int:narration_id>/<str:part>/", require_GET(sound), "sound"),
        at("edit/<str:box>/<int:pk>/", edit, "edit"),
        at("rewrite/<int:pk>/", rewrite, "rewrite"),
        at("chunk/<int:pk>/remove/", require_POST(remove), "remove_chunk"),
        at("accept/<int:report_id>/<int:number>/", require_POST(accept), "accept"),
        at("job/<str:name>/", require_POST(start), "job"),
        at("decide/", require_POST(decide), "decide"),
    ]


def _for_reviewers(view: Callable) -> Callable:
    def checked(request: HttpRequest, story_id: int, **values: object) -> HttpResponse:
        if not request.user.has_perm("content.change_story"):
            raise PermissionDenied
        story = get_object_or_404(Story.objects.select_related("unit__level__language"), pk=story_id)
        return view(request, story, **values)

    return checked


def review(request: HttpRequest, story: Story) -> HttpResponse:
    language = _language(story)
    paragraphs = page.paragraphs_of(story, language)
    lines = [line for paragraph in paragraphs for line in paragraph]
    job = story.jobs.first()
    is_working = job is not None and job.status in Job.ACTIVE
    report = story.validation_reports.first()
    narrations = page.players_of(story, lines)
    context = {
        **admin.site.each_context(request),
        "is_nav_sidebar_enabled": False,
        "title": story,
        "opts": Story._meta,
        "story": story,
        "language": language,
        "text": story.texts.filter(language=language).first(),
        "paragraphs": paragraphs,
        "questions": page.questions_of(story, language),
        "word_questions": word_questions(story, language),
        "narrations": narrations,
        "sounds": [_player(story, narration) for narration in narrations],
        "job": job,
        "is_working": is_working,
        "can_change": story.status in OPEN_FOR_CHANGES and not is_working,
        "report": report,
        "issues": _issues(report),
        "sound_problems": sound_problems(story) if lines else [],
        "problems": approval_problems(story) if story.status == Status.IN_REVIEW else [],
        "checklist": ChecklistForm(),
        "Status": Status,
        "Acceptance": ValidationReport.Acceptance,
    }
    return TemplateResponse(request, "review/story.html", context)


def sound(request: HttpRequest, story: Story, narration_id: int, part: str) -> HttpResponse:
    if part not in SOUNDS:
        raise Http404
    return sound_response(request, getattr(get_object_or_404(story.narrations, pk=narration_id), SOUNDS[part]))


def edit(request: HttpRequest, story: Story, box: str, pk: int) -> HttpResponse:
    corrections = correction_forms(story, _language(story), box, pk, request.POST or None)
    # Every part is looked at, so that all mistakes show at once.
    results = [form.is_valid() for form in corrections]
    if all(results):
        return _answer(lambda: save_corrections(story, corrections))
    return _box(request, corrections, is_chunk=box == "chunk", record=pk, story=story)


def rewrite(request: HttpRequest, story: Story, pk: int) -> HttpResponse:
    sentence = get_object_or_404(story.sentences, pk=pk)
    form = SentenceTextForm(request.POST or None, initial={"text": sentence.text})
    if request.method == "POST" and form.is_valid():
        return _answer(lambda: start_rewriting(sentence, form.cleaned_data["text"], request.user))
    return _box(request, [form], is_rewriting=True)


def remove(request: HttpRequest, story: Story, pk: int) -> HttpResponse:
    chunk = get_object_or_404(Chunk, pk=pk, sentence__story=story)
    return _answer(lambda: remove_phrase(chunk))


def accept(request: HttpRequest, story: Story, report_id: int, number: int) -> HttpResponse:
    report = get_object_or_404(story.validation_reports, pk=report_id)
    reason = request.POST.get("reason") or None
    if reason not in (None, *ValidationReport.Acceptance.values):
        raise Http404
    return _answer(lambda: accept_error(report, number, reason))


def start(request: HttpRequest, story: Story, name: str) -> HttpResponse:
    if name not in JOBS:
        raise Http404
    return _answer(lambda: JOBS[name](story, request.user))


def decide(request: HttpRequest, story: Story) -> HttpResponse:
    """The only form that leaves the page: what comes next is another status of the story."""
    target = request.POST.get("status")
    if target not in DECISIONS:
        raise Http404
    checklist = ChecklistForm(request.POST)
    try:
        if target != Status.APPROVED:
            change_status(story, target)
        elif checklist.is_valid():
            approve_story(story)
        else:
            raise ValidationError(checklist.errors["done"].data)
    except ValidationError as error:
        for text in error.messages:
            messages.error(request, text)
    else:
        messages.success(request, f"“{story}”: {Status(target).label}.")
    return redirect(reverse("admin:review_story", args=[story.pk]))


def _language(story: Story) -> Language:
    """The language of the explanations. The production allows one for each learning language, too."""
    languages = support_languages(story.language)
    if not languages:
        raise Http404(f"{story.language} dilinin kursu yok.")
    return languages[0]


def _player(story: Story, narration: page.Narration) -> dict:
    """What the script needs to follow a sound. A changed sound has another address: browsers keep the old one."""
    address = {
        part: f"{reverse('admin:review_sound', args=[story.pk, narration.pk, part])}?{narration.input_hash[:16]}"
        for part in SOUNDS
    }
    return {
        "voice": narration.voice.code,
        "story": address["story"],
        "words": address["words"],
        "sentences": narration.timings,
        "lead_ms": page.highlight_lead_ms(),
        "clips": [[narration.words["clips"][clip] for clip in sentence] for sentence in narration.words["sentences"]],
    }


def _issues(report: ValidationReport | None) -> list[dict]:
    """With their number in the report, the open errors first."""
    numbered = [issue | {"number": number} for number, issue in enumerate(report.issues if report else ())]
    for issue in numbered:
        issue["is_error"] = issue["severity"] == Severity.ERROR
        issue["accepted_as"] = issue["accepted"] and ValidationReport.Acceptance(issue["accepted"]).label
    return sorted(numbered, key=lambda issue: (not issue["is_error"], bool(issue["accepted"])))


def _box(request: HttpRequest, corrections: list, **context: object) -> HttpResponse:
    status = 422 if request.method == "POST" else 200
    return TemplateResponse(request, "review/box.html", {"parts": corrections, **context}, status=status)


def _answer(change: Callable[[], object]) -> HttpResponse:
    """For the script of the page: nothing when it worked, else the reason in words for the reviewer."""
    try:
        change()
    except ValidationError as error:
        return HttpResponse(" ".join(error.messages), status=409, content_type="text/plain; charset=utf-8")
    return HttpResponse(status=204)
