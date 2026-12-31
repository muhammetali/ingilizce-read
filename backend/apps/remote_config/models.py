"""Settings the app downloads, so that they can change without a new version in the stores."""

import json
from functools import cache
from pathlib import Path
from typing import Any

from django.core.exceptions import ValidationError
from django.db import models

from apps.core.models import TimeStampedModel

DEFAULTS_FILE = Path(__file__).parent / "defaults.json"

# An app older than the first has to be updated before it goes on; the second is the newest that both shops have.
# Nobody is asked for a version that their shop does not have: the app would show a screen that leads nowhere.
OLDEST_BUILD = "min_supported_build"
NEWEST_STORE_BUILD = "newest_store_build"


@cache
def defaults() -> dict[str, dict[str, Any]]:
    """Every known key with its first value and its description."""
    return {entry["key"]: entry for entry in json.loads(DEFAULTS_FILE.read_text(encoding="utf-8"))}


class ConfigEntry(TimeStampedModel):
    key = models.SlugField("anahtar", max_length=60, unique=True)
    value = models.JSONField("değer")
    description = models.CharField("açıklama", max_length=200, blank=True)
    is_public = models.BooleanField(
        "uygulamaya açık", default=True, help_text="Kapalıysa uygulama ilk değeri kullanır."
    )

    class Meta:
        verbose_name = "uzaktan ayar"
        verbose_name_plural = "uzaktan ayarlar"
        ordering = ("key",)

    def __str__(self):
        return self.key

    def clean(self):
        """A value of another kind would break the app on every phone at once."""
        if self.key not in defaults():
            raise ValidationError({"key": "Uygulama bu anahtarı tanımıyor."})
        expected = type(defaults()[self.key]["value"])
        if type(self.value) is not expected:
            kind = "true ya da false" if expected is bool else "tam sayı"
            raise ValidationError({"value": f"Bu ayarın değeri {kind} olmalı."})
        if expected is int and self.value < 0:
            raise ValidationError({"value": "Bu ayarın değeri eksi olamaz."})
        if self.key == OLDEST_BUILD and self.value > (newest := saved_value(NEWEST_STORE_BUILD)):
            raise ValidationError({"value": TOO_NEW.format(newest=newest, setting=NEWEST_STORE_BUILD)})
        if self.key == NEWEST_STORE_BUILD and self.value < (oldest := saved_value(OLDEST_BUILD)):
            raise ValidationError({"value": TOO_OLD.format(oldest=oldest, setting=OLDEST_BUILD)})


TOO_NEW = (
    "Şu an iki mağazada da yayında olan en yeni sürüm {newest}. Daha büyük bir numara herkesi, güncelleyemeyeceği "
    "bir ekranda bırakır. Yeni sürüm iki mağazada da yayına girdiyse önce {setting} ayarını yükselt."
)
TOO_OLD = "Şu an desteklenen en eski sürüm {oldest}; bu ayar onun altına inemez. Önce {setting} ayarını düşür."


def saved_value(key: str) -> Any:
    """What the panel has for a setting, or its first value. One of another kind counts as the first value too."""
    first = defaults()[key]["value"]
    saved = ConfigEntry.objects.filter(key=key).values_list("value", flat=True).first()
    return saved if type(saved) is type(first) else first
