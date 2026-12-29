"""What can go wrong in the production line, once for the log and once in words for the panel."""

from django.core.exceptions import ValidationError


class ProductionError(Exception):
    """The message is for the log; the panel shows `panel_text`."""

    panel_text = "Beklenmeyen bir hata oldu; ayrıntısı adımın günlüğünde."
    try_again = True


def panel_text(error: Exception) -> str:
    if isinstance(error, ValidationError):
        return " ".join(error.messages)
    return getattr(error, "panel_text", ProductionError.panel_text)


def worth_another_try(error: Exception) -> bool:
    """An unknown error may pass by itself; a refusal does not."""
    return not isinstance(error, ValidationError) and getattr(error, "try_again", True)
