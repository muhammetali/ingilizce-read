import logging

from django.conf import settings
from django.db import DatabaseError, connection
from django.http import HttpRequest
from ninja import Router, Status

from apps.api.errors import error_of
from apps.api.schemas import ErrorResponse, Health

logger = logging.getLogger(__name__)
router = Router()


@router.get("/health", response={200: Health, 503: ErrorResponse}, operation_id="health")
def health(request: HttpRequest) -> Status:
    try:
        with connection.cursor() as cursor:
            cursor.execute("SELECT 1")
    except DatabaseError:
        logger.exception("the database does not answer")
        return Status(503, error_of(503, "The database does not answer."))
    return Status(200, Health(version=settings.APP_VERSION))
