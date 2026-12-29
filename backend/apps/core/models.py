"""What the models of every app share. This app has no tables of its own."""

import uuid

from django.db import models


class TimeStampedModel(models.Model):
    created_at = models.DateTimeField("oluşturulma", auto_now_add=True)
    updated_at = models.DateTimeField("güncellenme", auto_now=True)

    class Meta:
        abstract = True


class PublicModel(TimeStampedModel):
    """A record that packages and the API refer to: by this id, never by the row number."""

    public_id = models.UUIDField("dış kimlik", default=uuid.uuid4, unique=True, editable=False)

    class Meta:
        abstract = True
