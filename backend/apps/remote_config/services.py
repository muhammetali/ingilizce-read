from typing import Any

from django.core.cache import cache
from django.db import transaction

from .models import ConfigEntry, defaults


@transaction.atomic
def seed_remote_config() -> list[str]:
    """Add the keys the database lacks and return them. Values changed in the panel stay."""
    existing = set(ConfigEntry.objects.values_list("key", flat=True))
    added = [key for key in defaults() if key not in existing]
    for key in added:
        entry = ConfigEntry(**defaults()[key])
        entry.full_clean()
        entry.save()
    return added


def app_config() -> dict[str, Any]:
    """The value of every setting the app knows. A hidden or missing one has its first value.

    Each server process looks again after a minute.
    """
    return cache.get_or_set("remote_config", _read_app_config, timeout=60)


def _read_app_config() -> dict[str, Any]:
    values = {key: entry["value"] for key, entry in defaults().items()}
    changed = ConfigEntry.objects.filter(is_public=True, key__in=values).values_list("key", "value")
    return values | dict(changed)
