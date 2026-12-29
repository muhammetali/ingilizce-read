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
