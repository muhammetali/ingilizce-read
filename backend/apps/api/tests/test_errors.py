"""Every refusal below the address of the API has one shape, whoever answers: a router, Ninja or Django itself."""

import pytest
from django.db import OperationalError, connection
from ninja.errors import HttpError

from apps.api.errors import CODES, REFUSED, error_of
from apps.api.schemas import ErrorResponse

pytestmark = pytest.mark.django_db

# The list of plan and contract: what the app and a person reading an answer may meet.
KNOWN = {
    401: "unauthorized",
    404: "not_found",
    409: "not_ready",
    422: "invalid_request",
    500: "internal_error",
    503: "database_unavailable",
}


def refusal(response) -> tuple[int, str]:
    """The status and the code of an answer that has the shape of every error and is not kept."""
    assert response["Content-Type"].startswith("application/json"), response.content[:80]
    assert response["Cache-Control"] == "no-store"
    error = ErrorResponse.model_validate(response.json()).error
    assert error.message
    return response.status_code, error.code


@pytest.mark.parametrize("path", ["/v1/nothing", "/v1/", "/v1/health/", "/v1/preview/stories/not-a-uuid"])
def test_an_address_that_the_api_does_not_have_is_not_found_in_its_own_words(client, path):
    assert refusal(client.get(path)) == (404, "not_found")


@pytest.mark.parametrize(("method", "path"), [("post", "/v1/health"), ("delete", "/v1/config")])
def test_a_method_that_an_address_does_not_take_is_refused_in_the_same_shape(client, method, path):
    response = getattr(client, method)(path)
    assert refusal(response) == (405, REFUSED)
    assert response["Allow"] == "GET"


def test_the_pages_outside_the_api_keep_their_own_answers(client, settings):
    for path in ("/nothing", f"/{settings.ADMIN_PATH}/nothing/", "/v10/health"):
        response = client.get(path)
        assert response.status_code in (302, 404), path
        assert "json" not in response["Content-Type"], path


def test_an_answer_that_is_no_refusal_is_left_alone(client):
    response = client.get("/v1/config")
    assert (response.status_code, response["Cache-Control"]) == (200, "public, max-age=300")


def test_every_code_comes_from_one_list_and_the_list_is_the_one_that_is_promised():
    assert CODES == KNOWN
    assert REFUSED == "refused"
    assert REFUSED not in CODES.values()
    for status, code in KNOWN.items():
        assert error_of(status, "Why.").error.code == code
    assert error_of(418, "Why.").error.code == REFUSED


def test_a_refusal_of_the_database_is_not_kept_either(client, monkeypatch):
    def refuse():
        raise OperationalError("connection refused")

    monkeypatch.setattr(connection, "cursor", refuse)
    assert refusal(client.get("/v1/health")) == (503, "database_unavailable")


def test_a_refusal_with_a_status_that_has_no_code_of_its_own_says_refused(client, monkeypatch):
    def teapot(*_, **__):
        raise HttpError(418, "No coffee here.")

    monkeypatch.setattr("apps.api.routers.config.app_config", teapot)
    response = client.get("/v1/config")
    assert refusal(response) == (418, REFUSED)
    assert response.json()["error"]["message"] == "No coffee here."


def test_something_that_breaks_is_an_error_of_the_server_and_says_nothing_of_itself(client, monkeypatch):
    def broken(*_, **__):
        raise RuntimeError("the secret inside")

    monkeypatch.setattr("apps.api.routers.config.app_config", broken)
    client.raise_request_exception = False
    response = client.get("/v1/config")
    assert refusal(response) == (500, "internal_error")
    assert "secret" not in response.content.decode()
