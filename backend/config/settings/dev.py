"""The developer's computer, in Docker."""

from config import env

from .base import *  # noqa: F403

DEBUG = env.boolean("DEBUG", default=True)
