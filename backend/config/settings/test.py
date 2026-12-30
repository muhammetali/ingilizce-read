"""Tests: no network, no real provider, no file outside the temporary folder."""

import tempfile
from pathlib import Path

from config import env

from .base import *  # noqa: F403
from .base import DATABASES

# An image whose tests run next to the others brings a database of its own.
DATABASES["default"]["TEST"] = {"NAME": env.optional("TEST_DATABASE", "test_litline")}

LLM_PROVIDER = LLM_MODEL = "fake"
LLM_EFFORT = ""
PARSER_PROVIDER = "fake"

_files = Path(tempfile.gettempdir()) / "litline-tests"
WORK_STORAGE_DIR = _files / "work"
PUBLISH_STORAGE = "filesystem"
PUBLISH_DIR = _files / "publish"

PASSWORD_HASHERS = ["django.contrib.auth.hashers.MD5PasswordHasher"]
