"""Tests: no network, no real provider, no file outside the temporary folder."""

import tempfile
from pathlib import Path

from .base import *  # noqa: F403

LLM_PROVIDER = LLM_MODEL = "fake"
LLM_EFFORT = ""
PARSER_PROVIDER = "fake"
TTS_PROVIDER = "fake"

_files = Path(tempfile.gettempdir()) / "litline-tests"
WORK_STORAGE_DIR = _files / "work"
PUBLISH_STORAGE = "filesystem"
PUBLISH_DIR = _files / "publish"

PASSWORD_HASHERS = ["django.contrib.auth.hashers.MD5PasswordHasher"]
