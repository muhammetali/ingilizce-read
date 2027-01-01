"""The one shape of every refusal of the API, and the one list of its codes."""

import json
from collections.abc import Callable

from django.http import HttpRequest, HttpResponse

from .schemas import ErrorDetail, ErrorResponse

API_PATH = "v1/"

# The code that goes with a status. The contract leaves the code open, so a new one does not break an old app.
CODES = {
    401: "unauthorized",
    404: "not_found",
    409: "not_ready",
    422: "invalid_request",
    500: "internal_error",
    503: "database_unavailable",
}
# Every other refusal.
REFUSED = "refused"


def error_of(status: int, message: str) -> ErrorResponse:
    return ErrorResponse(error=ErrorDetail(code=CODES.get(status, REFUSED), message=message))


class ErrorShape:
    """Below the address of the API every refusal has that shape and is not kept, whoever answers.

    Ninja answers a wrong method itself and Django an address that nothing has, each with a page of its own.
    Their status and their other headers stay; only what they say is put into the shape.
    """

    def __init__(self, get_response: Callable[[HttpRequest], HttpResponse]):
        self.get_response = get_response

    def __call__(self, request: HttpRequest) -> HttpResponse:
        response = self.get_response(request)
        if response.status_code < 400 or not request.path.startswith(f"/{API_PATH}"):
            return response
        if not response.get("Content-Type", "").startswith("application/json"):
            response.content = json.dumps(error_of(response.status_code, response.reason_phrase).model_dump())
            response["Content-Type"] = "application/json; charset=utf-8"
        response["Cache-Control"] = "no-store"
        return response
