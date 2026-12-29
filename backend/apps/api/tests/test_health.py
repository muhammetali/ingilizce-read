import pytest
from django.db import OperationalError, connection


@pytest.mark.django_db
def test_health_reports_the_running_version(client, settings):
    settings.APP_VERSION = "abc1234"
    response = client.get("/v1/health")
    assert response.status_code == 200
    assert response.json() == {"status": "ok", "version": "abc1234"}


@pytest.mark.django_db
def test_health_fails_when_the_database_does_not_answer(client, monkeypatch):
    def refuse():
        raise OperationalError("connection refused")

    monkeypatch.setattr(connection, "cursor", refuse)
    response = client.get("/v1/health")
    assert response.status_code == 503
    assert response.json() == {
        "error": {"code": "database_unavailable", "message": "The database does not answer."},
    }


@pytest.mark.parametrize("path", ["/v1/docs", "/v1/openapi.json"])
def test_the_api_does_not_publish_its_description(client, path):
    assert client.get(path).status_code == 404
