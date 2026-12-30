"""Answers of the API that are not part of a published package."""

from typing import Literal

from ninja import Schema
from pydantic import Field, create_model

from apps.publishing.schemas import BaseLayer, SupportLayer, Timings, WordClips
from apps.remote_config.models import defaults


class Health(Schema):
    status: Literal["ok"] = "ok"
    version: str


class ErrorDetail(Schema):
    code: str
    message: str


class ErrorResponse(Schema):
    """Every error of every endpoint has this shape."""

    error: ErrorDetail


# One field per entry of remote_config/defaults.json. The app's class gets the names and the first values from here,
# so that the app has them before it has reached the server for the first time.
RemoteConfig = create_model(
    "RemoteConfig",
    __base__=Schema,
    **{key: (type(entry["value"]), entry["value"]) for key, entry in defaults().items()},
)


class StoryPreview(Schema):
    base: BaseLayer
    support: SupportLayer
    timings: Timings
    audio_url: str = Field(description="Relative to the address of the API; needs the staff token too.")
    words: WordClips
    words_audio_url: str = Field(description="Relative to the address of the API; needs the staff token too.")
