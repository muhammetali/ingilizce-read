"""Stories that readers do not see yet, for the staff's own phones. Nothing here writes a file or a record."""

from typing import Literal
from uuid import UUID

from django.core.exceptions import ObjectDoesNotExist, ValidationError
from django.http import FileResponse, Http404, HttpRequest, HttpResponse
from django.shortcuts import get_object_or_404
from django.urls import reverse
from django.utils.http import urlencode
from ninja import Router
from ninja.errors import HttpError

from apps.api.auth import StaffTokenAuth
from apps.api.schemas import ErrorResponse, StoryPreview
from apps.curriculum.models import Course
from apps.publishing.schemas import CatalogManifest, CatalogStory, NarrationFiles, StoryFiles
from apps.publishing.services import PackageError, preview_catalog, preview_sound, preview_story

# by_alias: the packages call one of their fields `schema`, a name a Python class cannot use.
router = Router(auth=StaffTokenAuth(), by_alias=True)

Sound = Literal["audio", "words"]
ERRORS = {401: ErrorResponse, 404: ErrorResponse, 409: ErrorResponse}


@router.get("/catalog", response={200: CatalogManifest} | ERRORS, operation_id="previewCatalog")
def catalog(request: HttpRequest, response: HttpResponse, course: str) -> CatalogManifest:
    """The catalog with the stories under review. Its paths lead to the preview of each story."""
    response["Cache-Control"] = "no-store"
    found = get_object_or_404(Course.objects.select_related("learning_language", "support_language"), code=course)
    try:
        manifest = preview_catalog(found)
    except ValidationError as error:
        raise HttpError(409, " ".join(error.messages)) from error
    stories = [
        story.model_copy(update={"files": _preview_files(story, manifest.support_language)})
        for story in manifest.stories
    ]
    return manifest.model_copy(update={"stories": stories})


@router.get(
    "/stories/{uuid:public_id}",
    response={200: StoryPreview} | ERRORS,
    operation_id="previewStory",
    url_name="preview_story",
)
def story(request: HttpRequest, response: HttpResponse, public_id: UUID, support: str, voice: str) -> StoryPreview:
    """The files of one story in one answer, made by the code that publishes them."""
    response["Cache-Control"] = "no-store"
    try:
        package = preview_story(public_id, support=support, voice=voice)
    except ObjectDoesNotExist as error:
        raise Http404 from error
    except PackageError as error:
        raise HttpError(409, str(error)) from error
    narration = package.narrations[0]
    return StoryPreview(
        base=package.base,
        support=package.support,
        timings=narration.timings,
        audio_url=_sound_path(public_id, voice, "audio"),
        words=narration.words,
        words_audio_url=_sound_path(public_id, voice, "words"),
    )


# Not in the contract: the app follows the two addresses above and never builds this one.
@router.get(
    "/stories/{uuid:public_id}/{voice}/{sound}", response=ERRORS, url_name="preview_sound", include_in_schema=False
)
def sound(request: HttpRequest, public_id: UUID, voice: str, sound: Sound) -> FileResponse:
    try:
        opened, content_type = preview_sound(public_id, voice=voice, words=sound == "words")
    except ObjectDoesNotExist as error:
        raise Http404 from error
    except FileNotFoundError as error:
        raise HttpError(409, f"{voice} sesinin dosyası bulunamadı.") from error
    response = FileResponse(opened, content_type=content_type)
    response["Cache-Control"] = "no-store"
    return response


def _sound_path(story_id: UUID, voice: str, sound: Sound) -> str:
    return reverse("api-1:preview_sound", kwargs={"public_id": story_id, "voice": voice, "sound": sound})


def _preview_files(story: CatalogStory, support: str) -> StoryFiles:
    """The same files, with the addresses where the preview has them."""

    def layers(voice: str) -> str:
        path = reverse("api-1:preview_story", kwargs={"public_id": story.id})
        return f"{path}?{urlencode({'support': support, 'voice': voice})}"

    first = next(iter(story.files.narrations))
    return StoryFiles(
        base=story.files.base.model_copy(update={"path": layers(first)}),
        support=story.files.support.model_copy(update={"path": layers(first)}),
        narrations={
            voice: NarrationFiles(
                duration_ms=files.duration_ms,
                audio=files.audio.model_copy(update={"path": _sound_path(story.id, voice, "audio")}),
                timings=files.timings.model_copy(update={"path": layers(voice)}),
                words_audio=files.words_audio.model_copy(update={"path": _sound_path(story.id, voice, "words")}),
                words=files.words.model_copy(update={"path": layers(voice)}),
            )
            for voice, files in story.files.narrations.items()
        },
    )
