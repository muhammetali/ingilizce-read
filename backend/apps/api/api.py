"""The public API. The address of its description stays closed; it is exported to contracts/ instead."""

import logging

from django.conf import settings
from django.db import DatabaseError, connection
from django.http import HttpRequest
from ninja import NinjaAPI, Status

from .schemas import ErrorDetail, ErrorResponse, Health

logger = logging.getLogger(__name__)

api = NinjaAPI(title="Litline", version="1", docs_url=None, openapi_url=None)


@api.get("/health", response={200: Health, 503: ErrorResponse})
def health(request: HttpRequest) -> Status:
    try:
        with connection.cursor() as cursor:
            cursor.execute("SELECT 1")
    except DatabaseError:
        logger.exception("the database does not answer")
        error = ErrorDetail(code="database_unavailable", message="The database does not answer.")
        return Status(503, ErrorResponse(error=error))
    return Status(200, Health(version=settings.APP_VERSION))
