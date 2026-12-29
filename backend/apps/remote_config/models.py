"""Settings the app downloads, so that they can change without a new version in the stores."""

import json
from functools import cache
from pathlib import Path
from typing import Any

from django.core.exceptions import ValidationError
from django.db import models

from apps.core.models import TimeStampedModel

DEFAULTS_FILE = Path(__file__).parent / "defaults.json"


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
