"""What is taught, in which order: languages, courses, levels, grammar, words and units."""

from decimal import Decimal

from django.core.exceptions import ValidationError
from django.core.validators import MaxValueValidator, MinValueValidator
from django.db import models
from django.db.models import F, Q

from apps.core.models import PublicModel, TimeStampedModel


class Language(TimeStampedModel):
    class Direction(models.TextChoices):
        LTR = "ltr", "soldan sağa"
        RTL = "rtl", "sağdan sola"

    code = models.CharField("kod", max_length=35, unique=True, help_text="BCP 47 dil kodu.")
    name = models.CharField("ad", max_length=60, help_text="Dilin kendi dilindeki adı.")
    direction = models.CharField("yazı yönü", max_length=3, choices=Direction, default=Direction.LTR)
    extra_letters = models.CharField(
        "ek harfler",
        max_length=60,
        blank=True,
        help_text="a-z dışındaki harfleri, küçük. Uzun bir metinde hiçbiri geçmiyorsa denetim uyarır.",
    )
    is_active = models.BooleanField("etkin", default=True)

    class Meta:
        verbose_name = "dil"
        verbose_name_plural = "diller"
        ordering = ("code",)

    def __str__(self):
        return self.name


class Course(TimeStampedModel):
    code = models.SlugField("kod", unique=True, help_text="Öğrenilen dil ve destek dili.")
    learning_language = models.ForeignKey(
        Language, models.PROTECT, related_name="courses_teaching", verbose_name="öğrenilen dil"
    )
    support_language = models.ForeignKey(
        Language, models.PROTECT, related_name="courses_supporting", verbose_name="destek dili"
    )
    title = models.CharField("başlık", max_length=60, help_text="Destek dilinde.")
    is_published = models.BooleanField("yayında", default=False)

    class Meta:
        verbose_name = "kurs"
        verbose_name_plural = "kurslar"
        ordering = ("code",)
        constraints = (
            models.UniqueConstraint(fields=("learning_language", "support_language"), name="course_language_pair"),
            models.CheckConstraint(
                condition=~Q(learning_language=F("support_language")),
                name="course_languages_differ",
                violation_error_message="Öğrenilen dil ile destek dili aynı olamaz.",
            ),
        )

    def __str__(self):
        return self.code


class Level(TimeStampedModel):
    """The rules every story of the level follows. The story checks and the writing prompt read them here."""

    language = models.ForeignKey(Language, models.PROTECT, related_name="levels", verbose_name="dil")
    code = models.CharField(
        "kod", max_length=10, help_text="Katalogda ve telefonda geçer; bir yayın kullandıktan sonra değişmez."
    )
    order = models.PositiveSmallIntegerField("sıra", validators=[MinValueValidator(1)])
    min_words = models.PositiveSmallIntegerField("en az kelime", help_text="Bir hikâyede.")
    max_words = models.PositiveSmallIntegerField("en çok kelime", help_text="Bir hikâyede.")
    max_sentence_words = models.PositiveSmallIntegerField("cümlede en çok kelime")
    max_avg_sentence_words = models.DecimalField("cümle ortalaması en çok", max_digits=4, decimal_places=1)
    max_new_lexemes = models.PositiveSmallIntegerField("en çok yeni sözcük", help_text="Bir hikâyede.")
    min_known_ratio = models.DecimalField(
        "bilinen kelime oranı en az",
        max_digits=3,
        decimal_places=2,
        default=Decimal("0.95"),
        validators=[MinValueValidator(0), MaxValueValidator(1)],
        help_text="0 ile 1 arasında. Özel adlar sayılmaz.",
    )
    question_count = models.PositiveSmallIntegerField("soru sayısı", help_text="Bir hikâyenin testinde.")
    digits_allowed = models.BooleanField(
        "rakam kullanılabilir", default=False, help_text="Kapalıysa sayılar yazıyla yazılır."
    )
    sample_text = models.TextField("örnek paragraf", help_text="Karşılama ekranında görünür; öğrenilen dilde.")

    class Meta:
        verbose_name = "seviye"
        verbose_name_plural = "seviyeler"
        ordering = ("language", "order")
        constraints = (
            models.UniqueConstraint(fields=("language", "code"), name="level_code"),
            models.UniqueConstraint(fields=("language", "order"), name="level_order"),
            models.CheckConstraint(
                condition=Q(min_words__lte=F("max_words")),
                name="level_word_range",
                violation_error_message="En az kelime sayısı en çoktan büyük olamaz.",
            ),
            models.CheckConstraint(
                condition=Q(min_known_ratio__range=(0, 1)),
                name="level_known_ratio_range",
                violation_error_message="Bilinen kelime oranı 0 ile 1 arasında olmalı.",
            ),
        )

    def __str__(self):
        return self.code


class LevelText(TimeStampedModel):
    level = models.ForeignKey(Level, models.CASCADE, related_name="texts", verbose_name="seviye")
    language = models.ForeignKey(Language, models.PROTECT, related_name="+", verbose_name="destek dili")
    title = models.CharField("başlık", max_length=40)
    description = models.CharField("açıklama", max_length=120, help_text="Bir cümle.")

    class Meta:
        verbose_name = "seviye metni"
        verbose_name_plural = "seviye metinleri"
        constraints = (models.UniqueConstraint(fields=("level", "language"), name="level_text_language"),)

    def __str__(self):
        return self.title


class GrammarTopic(TimeStampedModel):
    language = models.ForeignKey(Language, models.PROTECT, related_name="grammar_topics", verbose_name="dil")
    code = models.SlugField("kod", max_length=60)
    title = models.CharField("başlık", max_length=80, help_text="Öğrenilen dilde.")
    intro_level = models.ForeignKey(
        Level,
        models.PROTECT,
        related_name="grammar_topics",
        verbose_name="açıldığı seviye",
        help_text="Hikâyeler bu seviyeden önce konuyu kullanamaz.",
    )
    order = models.PositiveSmallIntegerField("sıra")

    class Meta:
        verbose_name = "gramer konusu"
        verbose_name_plural = "gramer konuları"
        ordering = ("language", "intro_level__order", "order")
        constraints = (models.UniqueConstraint(fields=("language", "code"), name="grammar_topic_code"),)

    def __str__(self):
        return self.title

    def clean(self):
        if self.intro_level_id and self.intro_level.language_id != self.language_id:
            raise ValidationError({"intro_level": "Seviye, konunun diline ait olmalı."})


class GrammarTopicText(TimeStampedModel):
    topic = models.ForeignKey(GrammarTopic, models.CASCADE, related_name="texts", verbose_name="konu")
    language = models.ForeignKey(Language, models.PROTECT, related_name="+", verbose_name="destek dili")
    title = models.CharField("başlık", max_length=80)
    explanation = models.CharField("açıklama", max_length=300)

    class Meta:
        verbose_name = "gramer konusu metni"
        verbose_name_plural = "gramer konusu metinleri"
        constraints = (models.UniqueConstraint(fields=("topic", "language"), name="grammar_topic_text_language"),)

    def __str__(self):
        return self.title


class PartOfSpeech(models.TextChoices):
    """The universal part-of-speech tags."""

    NOUN = "NOUN", "isim"
    VERB = "VERB", "fiil"
    ADJ = "ADJ", "sıfat"
    ADV = "ADV", "zarf"
    PRON = "PRON", "zamir"
    DET = "DET", "belirleyici"
    ADP = "ADP", "edat"
    CCONJ = "CCONJ", "sıralama bağlacı"
    SCONJ = "SCONJ", "yan cümle bağlacı"
    NUM = "NUM", "sayı"
    AUX = "AUX", "yardımcı fiil"
    PART = "PART", "ek sözcük"
    INTJ = "INTJ", "ünlem"
    PROPN = "PROPN", "özel ad"


class Lexeme(TimeStampedModel):
    """A dictionary word: one base form with one part of speech."""

    MANUAL = "manual"
    """The source of a word whose level somebody gave in the panel. No list changes it."""
    FROM_STORY = "story"
    """The source of a word that no list has: it came up in a story, and its level is not known."""
    BASIC = "basic"
    """The source of the small list in `seed/`: numbers, days, pronouns and other words of every day."""
    NAME_HELP = (
        "Kök ve tür, paketlerde ve telefonda sözcüğün adıdır; yayınlanmış bir hikâye kullandıktan sonra değişmez."
    )

    language = models.ForeignKey(Language, models.PROTECT, related_name="lexemes", verbose_name="dil")
    lemma = models.CharField("kök", max_length=60, help_text=NAME_HELP)
    pos = models.CharField("tür", max_length=5, choices=PartOfSpeech, help_text=NAME_HELP)
    level = models.ForeignKey(
        Level, models.PROTECT, related_name="lexemes", verbose_name="seviye", null=True, blank=True
    )
    rank = models.PositiveIntegerField("sıklık sırası", null=True, blank=True)
    source = models.CharField("kaynak", max_length=20, default=MANUAL, help_text="Geldiği kelime listesi.")

    class Meta:
        verbose_name = "sözcük"
        verbose_name_plural = "sözcükler"
        ordering = ("language", "lemma", "pos")
        constraints = (models.UniqueConstraint(fields=("language", "lemma", "pos"), name="lexeme_lemma_pos"),)

    def __str__(self):
        return self.key

    @property
    def key(self) -> str:
        """How packages and the app name the word."""
        return f"{self.lemma}|{self.pos}"

    def clean(self):
        if self.level_id and self.level.language_id != self.language_id:
            raise ValidationError({"level": "Seviye, sözcüğün diline ait olmalı."})


class BannedTerm(TimeStampedModel):
    """A word that no story may have, in any of its forms."""

    language = models.ForeignKey(Language, models.PROTECT, related_name="banned_terms", verbose_name="dil")
    term = models.CharField("sözcük", max_length=60, help_text="Küçük harfle, kök biçiminde.")
    is_active = models.BooleanField("etkin", default=True, help_text="Silmek yerine kapatın; silinen geri eklenir.")

    class Meta:
        verbose_name = "yasaklı sözcük"
        verbose_name_plural = "yasaklı sözcükler"
        ordering = ("language", "term")
        constraints = (models.UniqueConstraint(fields=("language", "term"), name="banned_term"),)

    def __str__(self):
        return self.term

    def clean(self):
        self.term = self.term.strip().lower()


class LexemeGloss(TimeStampedModel):
    lexeme = models.ForeignKey(Lexeme, models.CASCADE, related_name="glosses", verbose_name="sözcük")
    language = models.ForeignKey(Language, models.PROTECT, related_name="+", verbose_name="destek dili")
    gloss = models.CharField("genel anlam", max_length=60)

    class Meta:
        verbose_name = "sözcük anlamı"
        verbose_name_plural = "sözcük anlamları"
        constraints = (models.UniqueConstraint(fields=("lexeme", "language"), name="lexeme_gloss_language"),)

    def __str__(self):
        return self.gloss


class Unit(PublicModel):
    """A handful of stories with the same characters."""

    level = models.ForeignKey(Level, models.PROTECT, related_name="units", verbose_name="seviye")
    order = models.PositiveSmallIntegerField("sıra", validators=[MinValueValidator(1)], help_text="Seviye içinde.")
    title = models.CharField("başlık", max_length=80, help_text="Öğrenilen dilde.")
    premise = models.TextField(
        "ünite notu", blank=True, help_text="Karakterler, ortam, ton. Hikâye yazımına girdi olur."
    )
    is_published = models.BooleanField("yayında", default=False)

    class Meta:
        verbose_name = "ünite"
        verbose_name_plural = "üniteler"
        ordering = ("level", "order")
        constraints = (models.UniqueConstraint(fields=("level", "order"), name="unit_order"),)

    def __str__(self):
        return self.title


class UnitText(TimeStampedModel):
    unit = models.ForeignKey(Unit, models.CASCADE, related_name="texts", verbose_name="ünite")
    language = models.ForeignKey(Language, models.PROTECT, related_name="+", verbose_name="destek dili")
    title = models.CharField("başlık", max_length=80)
    summary = models.CharField("özet", max_length=160, help_text="Bir cümle.")

    class Meta:
        verbose_name = "ünite metni"
        verbose_name_plural = "ünite metinleri"
        constraints = (models.UniqueConstraint(fields=("unit", "language"), name="unit_text_language"),)

    def __str__(self):
        return self.title
