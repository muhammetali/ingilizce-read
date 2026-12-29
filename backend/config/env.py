"""Reading environment variables. Only the settings modules use this; other code reads django.conf.settings.

An empty value counts as missing, so a line left blank in .env is reported instead of being used.
Errors name the variable and never show its value.
"""

import os
from collections.abc import Collection
from typing import Any
from urllib.parse import unquote, urlsplit

from django.core.exceptions import ImproperlyConfigured

_BOOLEANS = {"true": True, "1": True, "false": False, "0": False}


def optional(name: str, default: str = "") -> str:
    return os.environ.get(name, "").strip() or default


def required(name: str) -> str:
    value = optional(name)
    if not value:
        raise ImproperlyConfigured(f"The environment variable {name} is missing. .env.example describes it.")
    return value


def boolean(name: str, *, default: bool) -> bool:
    value = optional(name)
    if not value:
        return default
    if value.lower() not in _BOOLEANS:
        raise ImproperlyConfigured(f"The environment variable {name} must be true or false.")
    return _BOOLEANS[value.lower()]


def choice(name: str, allowed: Collection[str]) -> str:
    value = required(name)
    if value not in allowed:
        raise ImproperlyConfigured(f"The environment variable {name} must be one of: {', '.join(sorted(allowed))}.")
    return value


def items(name: str) -> list[str]:
    """A comma-separated list."""
    return [item.strip() for item in required(name).split(",") if item.strip()]


def database(name: str) -> dict[str, Any]:
    """A URL such as postgres://user:password@host:5432/name, as Django's DATABASES entry."""
    error = ImproperlyConfigured(
        f"The environment variable {name} must look like postgres://user:password@host:5432/name."
    )
    try:
        url = urlsplit(required(name))
        port = url.port
    except ValueError:
        raise error from None
    if url.scheme not in {"postgres", "postgresql"} or not url.hostname or not url.path.strip("/"):
        raise error
    return {
        "ENGINE": "django.db.backends.postgresql",
        "HOST": url.hostname,
        "PORT": port or 5432,
        "NAME": unquote(url.path.strip("/")),
        "USER": unquote(url.username or ""),
        "PASSWORD": unquote(url.password or ""),
    }
