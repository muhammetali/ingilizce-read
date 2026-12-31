from typing import NamedTuple


class ListedWord(NamedTuple):
    headword: str
    """As the list writes it."""
    pos: str
    level: str
    """The code of the level."""
