import django.db.models.deletion
from django.db import migrations, models

import apps.assessment.models


class Migration(migrations.Migration):
    """Word questions are made from the word meanings; only the wrong answers that a person chose are stored."""

    dependencies = [
        ("assessment", "0001_initial"),
        ("content", "0004_panel_names"),
        ("curriculum", "0003_language_extra_letters"),
    ]

    operations = [
        migrations.DeleteModel(name="VocabItem"),
        migrations.CreateModel(
            name="WrongMeanings",
            fields=[
                ("id", models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name="ID")),
                ("created_at", models.DateTimeField(auto_now_add=True, verbose_name="oluşturulma")),
                ("updated_at", models.DateTimeField(auto_now=True, verbose_name="güncellenme")),
                (
                    "options",
                    models.JSONField(
                        validators=[apps.assessment.models.validate_options], verbose_name="yanlış seçenekler"
                    ),
                ),
                (
                    "language",
                    models.ForeignKey(
                        on_delete=django.db.models.deletion.PROTECT,
                        related_name="+",
                        to="curriculum.language",
                        verbose_name="destek dili",
                    ),
                ),
                (
                    "token",
                    models.ForeignKey(
                        on_delete=django.db.models.deletion.CASCADE,
                        related_name="wrong_meanings",
                        to="content.token",
                        verbose_name="kelime",
                    ),
                ),
            ],
            options={
                "verbose_name": "yanlış seçenek düzeltmesi",
                "verbose_name_plural": "yanlış seçenek düzeltmeleri",
                "constraints": [models.UniqueConstraint(fields=("token", "language"), name="wrong_meanings_language")],
            },
        ),
    ]
