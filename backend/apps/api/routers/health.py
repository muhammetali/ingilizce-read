import logging

from django.conf import settings
from django.db import DatabaseError, connection
from django.http import HttpRequest
from ninja import Router, Status

from apps.api.schemas import ErrorDetail, ErrorResponse, Health

logger = logging.getLogger(__name__)
router = Router()


@router.get("/health", response={200: Health, 503: ErrorResponse}, operation_id="health")
def health(request: HttpRequest) -> Status:
    try:
        with connection.cursor() as cursor:
            cursor.execute("SELECT 1")
    except DatabaseError:
        logger.exception("the database does not answer")
        error = ErrorDetail(code="database_unavailable", message="The database does not answer.")
        return Status(503, ErrorResponse(error=error))
    return Status(200, Health(version=settings.APP_VERSION))
