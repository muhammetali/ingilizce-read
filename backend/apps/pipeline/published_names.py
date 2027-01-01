"""The names that published files carry and that phones keep: the code of a voice, the code of a level, the base form
and the kind of a dictionary word. Once something published uses one, it stays as it is."""

from django.db.models import Model

from apps.audio.models import Voice
from apps.content.models import Token
from apps.curriculum.models import Level, Lexeme
from apps.publishing.models import AudioPack, Release


def fixed_names(record: Model | None) -> tuple[str, ...]:
    """The fields of the record that must not change any more. None while nothing published uses them."""
    match record:
        case Voice():
            return ("code",) if AudioPack.objects.filter(voice=record).exists() else ()
        case Level():
            # The catalog of a course lists every level of its language.
            catalogs = Release.objects.filter(course__learning_language=record.language_id)
            return ("code",) if catalogs.filter(manifest__levels__contains=[{"code": record.code}]).exists() else ()
        case Lexeme():
            # The words a published story has today are the ones its next files will name.
            published = Token.objects.filter(lexeme=record, sentence__story__packs__isnull=False)
            return ("lemma", "pos") if published.exists() else ()
    return ()
