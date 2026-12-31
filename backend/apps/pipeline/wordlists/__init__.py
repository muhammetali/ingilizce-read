"""Lists of others that say at which level a learner knows a word.

Every list has a module of its own, the only one that knows how its file looks. The files are not part of this
repository; NOTICE names the lists and their terms.
"""

from collections.abc import Callable, Iterable, Mapping

from . import cefrj
from .base import ListedWord

READERS: Mapping[str, Callable[[bytes], Iterable[ListedWord]]] = {"cefrj": cefrj.read}
"""By the name that `Lexeme.source` keeps. A reader raises ValueError for a file that is not what it expects."""
