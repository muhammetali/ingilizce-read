from django.conf import settings
from django.db import models

from apps.core.models import TimeStampedModel


class StaffToken(TimeStampedModel):
    """Lets the preview mode of one phone in. Only the hash is stored; deleting the record locks the phone out."""

    user = models.ForeignKey(
        settings.AUTH_USER_MODEL, models.CASCADE, related_name="staff_tokens", verbose_name="kullanıcı", editable=False
    )
    name = models.CharField("ad", max_length=60, help_text="Hangi telefonda kullanılacağı.")
    token_hash = models.CharField("özet", max_length=64, unique=True, editable=False)

    class Meta:
        verbose_name = "önizleme jetonu"
        verbose_name_plural = "önizleme jetonları"
        ordering = ("-created_at",)

    def __str__(self):
        return self.name
