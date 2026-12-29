"""The public API. The address of its description stays closed; `export_openapi` writes it to contracts/ instead."""

import logging

from django.http import Http404, HttpRequest, HttpResponse
from ninja import NinjaAPI
from ninja.errors import HttpError, ValidationError

from .routers import config, health, preview
from .schemas import ErrorDetail, ErrorResponse

logger = logging.getLogger(__name__)

api = NinjaAPI(
    title="Litline",
    version="1",
    description="Written by `make gen`; not edited by hand.",
    docs_url=None,
    openapi_url=None,
)
api.add_router("", health.router)
api.add_router("", config.router)
api.add_router("/preview", preview.router)

CODES = {401: "unauthorized", 404: "not_found", 409: "not_ready"}


def _error(request: HttpRequest, status: int, code: str, message: str) -> HttpResponse:
    body = ErrorResponse(error=ErrorDetail(code=code, message=message))
    response = api.create_response(request, body.model_dump(), status=status)
    response["Cache-Control"] = "no-store"
    return response


@api.exception_handler(HttpError)
def _http_error(request: HttpRequest, error: HttpError) -> HttpResponse:
    return _error(request, error.status_code, CODES.get(error.status_code, "refused"), str(error))


@api.exception_handler(Http404)
def _not_found(request: HttpRequest, error: Http404) -> HttpResponse:
    return _error(request, 404, CODES[404], "There is no such record.")


@api.exception_handler(ValidationError)
def _invalid_request(request: HttpRequest, error: ValidationError) -> HttpResponse:
    first = error.errors[0]
    return _error(request, 422, "invalid_request", f"{first['loc'][-1]}: {first['msg']}")


@api.exception_handler(Exception)
def _unexpected(request: HttpRequest, error: Exception) -> HttpResponse:
    logger.error("%s %s failed", request.method, request.path, exc_info=error)
    return _error(request, 500, "internal_error", "Something went wrong on the server.")
