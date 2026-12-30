"""Comparing short meanings, such as "almak; ulaşmak", in any language.

The app does the same for the words of the review (wrong_meanings.dart); both are tested with
contracts/behaviour/meanings.json.
"""

import re

_SEPARATORS = re.compile(r"[;,/()]")


def mean_alike(one: str, other: str) -> bool:
    """Whether one of them could be taken for the other: a part of it is in a part of the other.

    Says yes too often rather than too seldom: "ev" is in "sevmek".
    """
    return any(a in b or b in a for a in _parts(one) for b in _parts(other))


def _parts(text: str) -> list[str]:
    # The four letters i of Turkish become one: no single rule turns capitals into small letters for every language.
    plain = text.casefold().replace("\u0307", "").replace("ı", "i")
    return [part.strip() for part in _SEPARATORS.split(plain) if part.strip()]
