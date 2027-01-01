"""The contract between the server and the app, from which the app's classes are generated."""

import json

from pydantic.json_schema import models_json_schema

from apps.publishing.schemas import POINTER_PATH, SCHEMA_VERSION, CatalogPointer, CourseIndex

from .api import api
from .errors import API_PATH

# Published files that no endpoint returns; the app reads them from the content address.
STATIC_FILES = (CatalogPointer, CourseIndex)


def openapi_document() -> str:
    """The same code always gives the same text."""
    document = json.loads(json.dumps(api.get_openapi_schema(path_prefix=f"/{API_PATH}")))
    _, definitions = models_json_schema(
        [(model, "serialization") for model in STATIC_FILES], ref_template="#/components/schemas/{model}"
    )
    schemas = document["components"]["schemas"]
    for name, schema in definitions["$defs"].items():
        if schemas.setdefault(name, schema) != schema:
            raise ValueError(f"Two different schemas are called {name}.")
    # What the app must know before it can read the first file; packages/api_client/tool/published.dart takes it over.
    document["x-published"] = {"schema": SCHEMA_VERSION, "pointer": POINTER_PATH}
    return json.dumps(document, indent=2, sort_keys=True, ensure_ascii=False) + "\n"
