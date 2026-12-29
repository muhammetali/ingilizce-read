"""The questions after a story."""

from typing import Any

from django.core.exceptions import ValidationError
from django.db import models

from apps.content.models import Story
from apps.core.models import ReviewedModel, TimeStampedModel
from apps.curriculum.models import Language


def validate_options(options: Any) -> None:
    texts = options if isinstance(options, list) else []
    if not texts or not all(isinstance(text, str) and text.strip() for text in texts):
        raise ValidationError("Seçenekler boş olmayan metinlerden oluşan bir liste olmalı.")
    if len(set(texts)) != len(texts):
        raise ValidationError("Seçenekler birbirinden farklı olmalı.")


def check_answer(options: Any, answer: int | None, option_count: int) -> None:
    if not isinstance(options, list) or len(options) != option_count:
        raise ValidationError({"options": f"Bu soruda {option_count} seçenek olmalı."})
    if answer is None or answer >= option_count:
        raise ValidationError({"answer": "Doğru yanıt seçeneklerden biri olmalı."})


class Question(TimeStampedModel):
    """Asks whether the reader understood the story, in the language of the story."""

    class Kind(models.TextChoices):
        MCQ = "mcq", "çoktan seçmeli"
        TRUE_FALSE = "true_false", "doğru yanlış"

    OPTION_COUNTS = {Kind.MCQ: 3, Kind.TRUE_FALSE: 2}  # noqa: RUF012

    story = models.ForeignKey(Story, models.CASCADE, related_name="questions", verbose_name="hikâye")
    index = models.PositiveSmallIntegerField("sıra", help_text="0'dan.")
    kind = models.CharField("tür", max_length=10, choices=Kind)
    prompt = models.CharField("soru", max_length=200)
    options = models.JSONField("seçenekler", validators=[validate_options])
    answer = models.PositiveSmallIntegerField("doğru seçenek", help_text="0'dan.")
    evidence_sentence = models.PositiveSmallIntegerField("dayandığı cümle", help_text="Cümlenin sırası, 0'dan.")

    class Meta:
        verbose_name = "soru"
        verbose_name_plural = "sorular"
        ordering = ("story", "index")
        constraints = (models.UniqueConstraint(fields=("story", "index"), name="question_index"),)

    def __str__(self):
        return self.prompt

    def clean(self):
        if self.kind in self.OPTION_COUNTS:
            check_answer(self.options, self.answer, self.OPTION_COUNTS[self.kind])
        if not self.story.sentences.filter(index=self.evidence_sentence).exists():
            raise ValidationError({"evidence_sentence": "Hikâyede böyle bir cümle yok."})


class QuestionText(ReviewedModel):
    question = models.ForeignKey(Question, models.CASCADE, related_name="texts", verbose_name="soru")
    language = models.ForeignKey(Language, models.PROTECT, related_name="+", verbose_name="destek dili")
    prompt = models.CharField("soru", max_length=200)
    options = models.JSONField("seçenekler", validators=[validate_options], help_text="Sorudaki sırayla.")
    explanation = models.CharField("açıklama", max_length=160)

    class Meta:
        verbose_name = "soru metni"
        verbose_name_plural = "soru metinleri"
        constraints = (models.UniqueConstraint(fields=("question", "language"), name="question_text_language"),)

    def __str__(self):
        return self.prompt

    def clean(self):
        if len(self.options) != len(self.question.options):
            raise ValidationError({"options": "Seçenek sayısı sorudakiyle aynı olmalı."})


class VocabItem(ReviewedModel):
    """Asks what a word means in its sentence. Publishing produces it from the word meanings."""

    OPTION_COUNT = 3

    story = models.ForeignKey(Story, models.CASCADE, related_name="vocab_items", verbose_name="hikâye")
    language = models.ForeignKey(Language, models.PROTECT, related_name="+", verbose_name="destek dili")
    index = models.PositiveSmallIntegerField("sıra", help_text="0'dan.")
    sentence_index = models.PositiveSmallIntegerField("cümle", help_text="Cümlenin sırası, 0'dan.")
    token_index = models.PositiveSmallIntegerField("kelime", help_text="Kelimenin cümledeki sırası, 0'dan.")
    options = models.JSONField("anlamlar", validators=[validate_options])
    answer = models.PositiveSmallIntegerField("doğru seçenek", help_text="0'dan.")

    class Meta:
        verbose_name = "kelime sorusu"
        verbose_name_plural = "kelime soruları"
        ordering = ("story", "language", "index")
        constraints = (models.UniqueConstraint(fields=("story", "language", "index"), name="vocab_item_index"),)

    def __str__(self):
        return f"{self.sentence_index}:{self.token_index}"

    def clean(self):
        check_answer(self.options, self.answer, self.OPTION_COUNT)
        if not self.story.sentences.filter(index=self.sentence_index, tokens__index=self.token_index).exists():
            raise ValidationError({"token_index": "Hikâyede böyle bir kelime yok."})
