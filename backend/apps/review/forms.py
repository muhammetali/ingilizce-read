"""The boxes in which a reviewer corrects a story. Names, lengths and help texts come from the models."""

from django import forms
from django.core.exceptions import ValidationError

from apps.assessment.models import Question, QuestionText, WrongMeanings
from apps.content.models import (
    Chunk,
    ChunkGloss,
    Sentence,
    SentenceNote,
    SentenceTranslation,
    Story,
    StoryText,
    Token,
    TokenGloss,
)
from apps.curriculum.models import Language, LexemeGloss
from apps.pipeline.language.words import WordForm
from apps.pipeline.lexemes import forget_unused, is_dictionary_word, lexeme_of

CHECKLIST = (
    "Hikâyeyi baştan sona dinledim; ses doğal, yanlış okunan kelime yok.",
    "Vurgu sesle birlikte ilerliyor; kayan cümle yok.",
    "Çeviriler doğal Türkçe; anlam doğru.",
    "Rastgele on kelimeye baktım; anlamları bu cümleye uygun.",
    "Öbekler gerçekten öbek.",
    "Sorular hikâyeden yanıtlanabiliyor; doğru yanıt tek.",
    "Kabul ettiğim hataları tek tek okudum.",
    "Hikâye içerik sınırlarına uygun.",
)


class ChecklistForm(forms.Form):
    """What only a person can say about a story."""

    done = forms.MultipleChoiceField(
        choices=list(enumerate(CHECKLIST)), widget=forms.CheckboxSelectMultiple, label="İnceleme listesi"
    )

    def clean_done(self) -> list[str]:
        if len(self.cleaned_data["done"]) != len(CHECKLIST):
            raise ValidationError("İnceleme listesinin tamamı işaretlenmeden hikâye onaylanmaz.")
        return self.cleaned_data["done"]


class LinesField(forms.CharField):
    """A list of texts, one in each line."""

    widget = forms.Textarea(attrs={"rows": 3})

    def __init__(self, *, encoder: object = None, decoder: object = None, **kwargs) -> None:
        # The model field offers what a JSON field of a form would need.
        super().__init__(**kwargs)

    def prepare_value(self, value: object) -> object:
        return "\n".join(value) if isinstance(value, list) else value

    def to_python(self, value: object) -> list[str]:
        lines = value if isinstance(value, list) else str(value or "").splitlines()
        return [line.strip() for line in lines if line.strip()]


class CorrectionForm(forms.ModelForm):
    """The part of a box that belongs to one record."""

    def store(self) -> None:
        self.save()


class StoryTitleForm(CorrectionForm):
    class Meta:
        model = Story
        fields = ("title",)

    def clean_title(self) -> str:
        if not self.cleaned_data["title"]:
            raise ValidationError("Başlık boş olamaz.")
        return self.cleaned_data["title"]


class StoryTextForm(CorrectionForm):
    class Meta:
        model = StoryText
        fields = ("title",)


class TranslationForm(CorrectionForm):
    class Meta:
        model = SentenceTranslation
        fields = ("text",)
        widgets = {"text": forms.Textarea(attrs={"rows": 3})}  # noqa: RUF012


class NoteForm(CorrectionForm):
    """Most sentences have no remark; an empty one takes it away."""

    class Meta:
        model = SentenceNote
        fields = ("text",)
        widgets = {"text": forms.Textarea(attrs={"rows": 2})}  # noqa: RUF012

    def __init__(self, *args, **kwargs) -> None:
        super().__init__(*args, **kwargs)
        self.fields["text"].required = False

    def store(self) -> None:
        if self.cleaned_data["text"]:
            self.save()
        elif self.instance.pk:
            self.instance.delete()


class GlossForm(CorrectionForm):
    class Meta:
        model = TokenGloss
        fields = ("gloss", "note")


class TokenForm(CorrectionForm):
    class Meta:
        model = Token
        fields = ("spoken_as", "lemma", "pos")

    lexeme_gloss = LexemeGloss._meta.get_field("gloss").formfield(
        required=False, help_text="Sözlükte durur; kelimenin geçtiği bütün hikâyelerde görünür."
    )

    def __init__(self, *args, language: Language, **kwargs) -> None:
        super().__init__(*args, **kwargs)
        self.language = language
        if lexeme := self.instance.lexeme:
            self.initial["lexeme_gloss"] = str(lexeme.glosses.filter(language=language).first() or "")

    def clean(self) -> dict:
        values = super().clean()
        if "lemma" in values and "pos" in values:
            self.form = WordForm(values["lemma"], values["pos"], self.instance.is_contraction)
            if is_dictionary_word(self.form) and not values.get("lexeme_gloss"):
                self.add_error("lexeme_gloss", "Sözlükteki her kelimenin genel anlamı olmalı.")
        return values

    def store(self) -> None:
        token, language = self.save(commit=False), self.instance.sentence.story.language
        if {"lemma", "pos"} & set(self.changed_data):
            token.lexeme = lexeme_of(self.form, language)
        token.save()
        # The word it was taken for before may be one that only this story had.
        forget_unused(language)
        if token.lexeme is None:
            return
        gloss, is_new = LexemeGloss.objects.get_or_create(
            lexeme=token.lexeme, language=self.language, defaults={"gloss": self.cleaned_data["lexeme_gloss"]}
        )
        # Another word may have come in place of the old one: it keeps the meaning it has in the dictionary.
        if not is_new and "lexeme_gloss" in self.changed_data:
            gloss.gloss = self.cleaned_data["lexeme_gloss"]
            gloss.save()


class ChunkForm(CorrectionForm):
    class Meta:
        model = Chunk
        fields = ("kind",)


class ChunkGlossForm(CorrectionForm):
    class Meta:
        model = ChunkGloss
        fields = ("gloss", "note")


class QuestionForm(CorrectionForm):
    class Meta:
        model = Question
        fields = ("prompt", "options", "answer", "evidence_sentence")
        field_classes = {"options": LinesField}  # noqa: RUF012

    def __init__(self, *args, **kwargs) -> None:
        super().__init__(*args, **kwargs)
        question = self.instance
        self.fields["options"].help_text = "Her satıra bir seçenek."
        count = Question.OPTION_COUNTS[question.kind]
        self._choose("answer", [(number, f"{number + 1}. seçenek") for number in range(count)])
        self._choose("evidence_sentence", list(question.story.sentences.values_list("index", "text")))

    def _choose(self, name: str, choices: list[tuple[int, str]]) -> None:
        self.fields[name] = forms.TypedChoiceField(choices=choices, coerce=int, label=self.fields[name].label)


class QuestionTextForm(CorrectionForm):
    class Meta:
        model = QuestionText
        fields = ("prompt", "options", "explanation")
        field_classes = {"options": LinesField}  # noqa: RUF012

    def __init__(self, *args, **kwargs) -> None:
        super().__init__(*args, **kwargs)
        self.fields["options"].help_text = "Her satıra bir seçenek, yukarıdaki sırayla."


class WrongMeaningsForm(CorrectionForm):
    """An empty one leaves the choice to the code again."""

    class Meta:
        model = WrongMeanings
        fields = ("options",)
        field_classes = {"options": LinesField}  # noqa: RUF012

    def __init__(self, *args, **kwargs) -> None:
        super().__init__(*args, **kwargs)
        self.fields["options"].required = False
        self.fields["options"].help_text = "Her satıra bir anlam. Boş bırakılırsa hikâyenin kelimelerinden seçilir."

    def store(self) -> None:
        if self.cleaned_data["options"]:
            self.save()
        elif self.instance.pk:
            self.instance.delete()


class SentenceTextForm(forms.Form):
    """Not a correction that is saved at once: a job does the work."""

    text = Sentence._meta.get_field("text").formfield(widget=forms.Textarea(attrs={"rows": 3}))
