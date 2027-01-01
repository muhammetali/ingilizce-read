"""The public API. The address of its description stays closed; `export_openapi` writes it to contracts/ instead."""

import logging

from django.http import Http404, HttpRequest, HttpResponse
from ninja import NinjaAPI
from ninja.errors import HttpError, ValidationError

from .errors import error_of
from .routers import config, health, preview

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


def _error(request: HttpRequest, status: int, message: str) -> HttpResponse:
    """The code comes from the status (errors.py), and `ErrorShape` keeps the answer from being stored."""
    return api.create_response(request, error_of(status, message).model_dump(), status=status)


@api.exception_handler(HttpError)
def _http_error(request: HttpRequest, error: HttpError) -> HttpResponse:
    return _error(request, error.status_code, str(error))


@api.exception_handler(Http404)
def _not_found(request: HttpRequest, error: Http404) -> HttpResponse:
    return _error(request, 404, "There is no such record.")


@api.exception_handler(ValidationError)
def _invalid_request(request: HttpRequest, error: ValidationError) -> HttpResponse:
    first = error.errors[0]
    return _error(request, 422, f"{first['loc'][-1]}: {first['msg']}")


@api.exception_handler(Exception)
def _unexpected(request: HttpRequest, error: Exception) -> HttpResponse:
    logger.error("%s %s failed", request.method, request.path, exc_info=error)
    return _error(request, 500, "Something went wrong on the server.")
