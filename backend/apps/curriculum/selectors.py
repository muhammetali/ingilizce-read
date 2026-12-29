from .models import Language


def support_languages(learning_language: Language) -> list[Language]:
    """The languages in which stories of this language are explained."""
    return list(Language.objects.filter(courses_supporting__learning_language=learning_language).order_by("code"))
