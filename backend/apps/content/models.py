"""The stories: sentences, their words, and what a reader needs to understand them."""

from django.core.validators import MinValueValidator
from django.db import models
from django.db.models import F, Q

from apps.core.models import PublicModel, ReviewedModel, TimeStampedModel
from apps.curriculum.models import GrammarTopic, Language, Lexeme, PartOfSpeech, Unit


class Story(PublicModel):
    class Status(models.TextChoices):
        DRAFT = "draft", "taslak"
        IN_REVIEW = "in_review", "incelemede"
        APPROVED = "approved", "onaylı"
        PUBLISHED = "published", "yayında"
        ARCHIVED = "archived", "arşivde"

    unit = models.ForeignKey(Unit, models.PROTECT, related_name="stories", verbose_name="ünite")
    order = models.PositiveSmallIntegerField("sıra", validators=[MinValueValidator(1)], help_text="Ünite içinde.")
    title = models.CharField("başlık", max_length=80, blank=True, help_text="Öğrenilen dilde; üretimle gelir.")
    brief = models.TextField("konu notu", blank=True, help_text="Hikâyede ne olacağı. Hikâye yazımına girdi olur.")
    summary = models.TextField(
        "özet",
        blank=True,
        help_text="Öğrenilen dilde bir cümle. Ünitenin sonraki hikâyelerini yazan modele verilir; okuyana görünmez.",
    )
    target_lexemes = models.ManyToManyField(
        Lexeme,
        related_name="target_stories",
        verbose_name="hedef sözcükler",
        blank=True,
        help_text="Bu hikâyede öğretilmek istenen sözcükler.",
    )
    status = models.CharField("durum", max_length=10, choices=Status, default=Status.DRAFT, editable=False)
    word_count = models.PositiveIntegerField("kelime sayısı", default=0, editable=False)
    sentence_count = models.PositiveIntegerField("cümle sayısı", default=0, editable=False)
    review_notes = models.TextField("İnceleme notları", blank=True)

    class Meta:
        verbose_name = "hikâye"
        verbose_name_plural = "hikâyeler"
        ordering = ("unit", "order")
        constraints = (models.UniqueConstraint(fields=("unit", "order"), name="story_order"),)

    def __str__(self):
        return self.title or f"{self.unit} {self.order}"

    @property
    def language(self) -> Language:
        """The language the story is written in."""
        return self.unit.level.language


class StoryText(ReviewedModel):
    story = models.ForeignKey(Story, models.CASCADE, related_name="texts", verbose_name="hikâye")
    language = models.ForeignKey(Language, models.PROTECT, related_name="+", verbose_name="destek dili")
    title = models.CharField("başlık", max_length=80)

    class Meta:
        verbose_name = "hikâye metni"
        verbose_name_plural = "hikâye metinleri"
        constraints = (models.UniqueConstraint(fields=("story", "language"), name="story_text_language"),)

    def __str__(self):
        return self.title


class Sentence(TimeStampedModel):
    """Written by `services.replace_sentences` only, which checks the text and the places of its words."""

    story = models.ForeignKey(Story, models.CASCADE, related_name="sentences", verbose_name="hikâye")
    index = models.PositiveSmallIntegerField("sıra", help_text="Hikâye içinde, 0'dan.")
    paragraph_index = models.PositiveSmallIntegerField("paragraf", help_text="0'dan.")
    text = models.TextField("metin")

    class Meta:
        verbose_name = "cümle"
        verbose_name_plural = "cümleler"
        ordering = ("story", "index")
        constraints = (models.UniqueConstraint(fields=("story", "index"), name="sentence_index"),)

    def __str__(self):
        return self.text


class Token(TimeStampedModel):
    """A word of a sentence: `sentence.text[start:end]`. Punctuation stays in the sentence and is no token."""

    sentence = models.ForeignKey(Sentence, models.CASCADE, related_name="tokens", verbose_name="cümle")
    index = models.PositiveSmallIntegerField("sıra", help_text="Cümle içinde, 0'dan.")
    text = models.CharField("kelime", max_length=60)
    start = models.PositiveSmallIntegerField("başlangıç")
    end = models.PositiveSmallIntegerField("bitiş", help_text="Bu konum dahil değildir.")
    lexeme = models.ForeignKey(
        Lexeme,
        models.PROTECT,
        related_name="tokens",
        verbose_name="sözcük",
        null=True,
        blank=True,
        help_text="Özel adlarda ve rakamla yazılan sayılarda boştur.",
    )
    lemma = models.CharField("kök", max_length=60)
    pos = models.CharField("tür", max_length=5, choices=PartOfSpeech)
    is_contraction = models.BooleanField("kısaltma", default=False)
    spoken_as = models.CharField(
        "sese verilen yazım",
        max_length=60,
        blank=True,
        help_text="Yazılışı iki türlü okunabilen kelime için: “close” yerine “cloze”. Boşsa kelimenin kendisi okunur.",
    )

    class Meta:
        verbose_name = "kelime"
        verbose_name_plural = "kelimeler"
        ordering = ("sentence", "index")
        constraints = (
            models.UniqueConstraint(fields=("sentence", "index"), name="token_index"),
            models.CheckConstraint(condition=Q(end__gt=F("start")), name="token_not_empty"),
        )

    def __str__(self):
        return self.text


class Chunk(TimeStampedModel):
    """Neighbouring words with one meaning together. Written by `services.replace_chunks` only."""

    class Kind(models.TextChoices):
        PHRASAL_VERB = "phrasal_verb", "öbek fiil"
        IDIOM = "idiom", "deyim"
        COLLOCATION = "collocation", "eşdizim"
        FIXED = "fixed", "kalıp"

    sentence = models.ForeignKey(Sentence, models.CASCADE, related_name="chunks", verbose_name="cümle")
    index = models.PositiveSmallIntegerField("sıra", help_text="Cümle içinde, 0'dan.")
    start_token = models.PositiveSmallIntegerField("İlk kelime")
    end_token = models.PositiveSmallIntegerField("son kelime", help_text="Bu kelime dahildir.")
    kind = models.CharField("tür", max_length=12, choices=Kind)

    class Meta:
        verbose_name = "öbek"
        verbose_name_plural = "öbekler"
        ordering = ("sentence", "index")
        constraints = (
            models.UniqueConstraint(fields=("sentence", "index"), name="chunk_index"),
            models.CheckConstraint(condition=Q(end_token__gte=F("start_token")), name="chunk_not_empty"),
        )

    def __str__(self):
        return f"{self.get_kind_display()} {self.start_token}-{self.end_token}"


class SentenceTranslation(ReviewedModel):
    sentence = models.ForeignKey(Sentence, models.CASCADE, related_name="translations", verbose_name="cümle")
    language = models.ForeignKey(Language, models.PROTECT, related_name="+", verbose_name="destek dili")
    text = models.TextField("çeviri")

    class Meta:
        verbose_name = "çeviri"
        verbose_name_plural = "çeviriler"
        constraints = (models.UniqueConstraint(fields=("sentence", "language"), name="sentence_translation_language"),)

    def __str__(self):
        return self.text


class TokenGloss(ReviewedModel):
    token = models.ForeignKey(Token, models.CASCADE, related_name="glosses", verbose_name="kelime")
    language = models.ForeignKey(Language, models.PROTECT, related_name="+", verbose_name="destek dili")
    gloss = models.CharField("anlam", max_length=40, help_text="Bu cümledeki anlamı.")
    note = models.CharField("not", max_length=80, blank=True)

    class Meta:
        verbose_name = "kelime anlamı"
        verbose_name_plural = "kelime anlamları"
        constraints = (models.UniqueConstraint(fields=("token", "language"), name="token_gloss_language"),)

    def __str__(self):
        return self.gloss


class ChunkGloss(ReviewedModel):
    chunk = models.ForeignKey(Chunk, models.CASCADE, related_name="glosses", verbose_name="öbek")
    language = models.ForeignKey(Language, models.PROTECT, related_name="+", verbose_name="destek dili")
    gloss = models.CharField("anlam", max_length=60)
    note = models.CharField("not", max_length=80, blank=True)

    class Meta:
        verbose_name = "öbek anlamı"
        verbose_name_plural = "öbek anlamları"
        constraints = (models.UniqueConstraint(fields=("chunk", "language"), name="chunk_gloss_language"),)

    def __str__(self):
        return self.gloss


class SentenceNote(ReviewedModel):
    """A short remark on the grammar of one sentence. Most sentences have none."""

    sentence = models.ForeignKey(Sentence, models.CASCADE, related_name="notes", verbose_name="cümle")
    language = models.ForeignKey(Language, models.PROTECT, related_name="+", verbose_name="destek dili")
    grammar_topic = models.ForeignKey(
        GrammarTopic, models.PROTECT, related_name="+", verbose_name="gramer konusu", null=True, blank=True
    )
    text = models.CharField("not", max_length=200)

    class Meta:
        verbose_name = "cümle notu"
        verbose_name_plural = "cümle notları"
        constraints = (models.UniqueConstraint(fields=("sentence", "language"), name="sentence_note_language"),)

    def __str__(self):
        return self.text
