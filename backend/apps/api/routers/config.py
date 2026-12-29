from typing import Any

from django.http import HttpRequest, HttpResponse
from ninja import Router

from apps.api.schemas import RemoteConfig
from apps.remote_config.services import app_config

router = Router()


@router.get("/config", response=RemoteConfig, operation_id="config")
def config(request: HttpRequest, response: HttpResponse) -> dict[str, Any]:
    # On the answer, not around the view: an error must not be kept for five minutes.
    response["Cache-Control"] = "public, max-age=300"
    return app_config()
