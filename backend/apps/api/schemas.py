"""Answers of the API that are not part of a published package."""

from typing import Literal

from ninja import Schema


class Health(Schema):
    status: Literal["ok"] = "ok"
    version: str


class ErrorDetail(Schema):
    code: str
    message: str


class ErrorResponse(Schema):
    """Every error of every endpoint has this shape."""

    error: ErrorDetail
