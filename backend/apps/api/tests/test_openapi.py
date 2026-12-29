import json

from django.core.management import call_command

from apps.api.openapi import openapi_document
from apps.publishing import schemas
from apps.remote_config.models import defaults

FILES = ("BaseLayer", "SupportLayer", "Timings", "WordClips", "CatalogManifest", "CatalogPointer", "CourseIndex")


def test_the_command_always_prints_the_same_document(capsys):
    call_command("export_openapi")
    first = capsys.readouterr().out
    call_command("export_openapi")
    assert first == capsys.readouterr().out == openapi_document()


def test_every_published_file_is_in_the_contract():
    components = json.loads(openapi_document())["components"]["schemas"]
    assert set(FILES) == {name for name, model in vars(schemas).items() if _is_document(model)}
    for name in FILES:
        assert components[name]["properties"]["schema"]["type"] == "integer"
        assert "schema" in components[name]["required"]


def _is_document(model):
    return isinstance(model, type) and issubclass(model, schemas.Document) and model is not schemas.Document


def test_the_contract_lets_the_app_ignore_new_fields():
    assert 'additionalProperties": false' not in openapi_document()


def test_the_settings_of_the_app_have_their_types():
    config = json.loads(openapi_document())["components"]["schemas"]["RemoteConfig"]
    assert set(config["required"]) == set(defaults())
    assert config["properties"]["ads_enabled"]["type"] == "boolean"
    assert config["properties"]["review_daily_limit"]["type"] == "integer"


def test_every_answer_has_a_schema():
    for path, methods in json.loads(openapi_document())["paths"].items():
        for operation in methods.values():
            for status, response in operation["responses"].items():
                assert response["content"]["application/json"]["schema"], (path, status)
