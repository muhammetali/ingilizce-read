"""The live server: HTTPS ends at the proxy in front, which says so in X-Forwarded-Proto."""

from config import env

from .base import *  # noqa: F403

ADMIN_PATH = env.required("ADMIN_PATH")

SECURE_PROXY_SSL_HEADER = ("HTTP_X_FORWARDED_PROTO", "https")
SECURE_SSL_REDIRECT = True
SECURE_HSTS_SECONDS = 31_536_000
SESSION_COOKIE_SECURE = True
CSRF_COOKIE_SECURE = True
