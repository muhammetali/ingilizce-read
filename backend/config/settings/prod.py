"""The live server: HTTPS ends at the proxy in front, which says so in X-Forwarded-Proto."""

from config import env

from .base import *  # noqa: F403

ADMIN_PATH = env.required("ADMIN_PATH")

SECURE_PROXY_SSL_HEADER = ("HTTP_X_FORWARDED_PROTO", "https")
SECURE_SSL_REDIRECT = True
SECURE_HSTS_SECONDS = 31_536_000
SECURE_HSTS_INCLUDE_SUBDOMAINS = True
# Browsers would "preload" a whole domain only, and this one belongs to other projects as well.
SILENCED_SYSTEM_CHECKS = ["security.W021"]
SESSION_COOKIE_SECURE = True
CSRF_COOKIE_SECURE = True

# The files of the panel, collected while the image is built. Their names change with what is in them, so a browser
# never mixes two versions.
STATIC_ROOT = BASE_DIR / "static"  # noqa: F405
STORAGES = {
    "default": {"BACKEND": "django.core.files.storage.FileSystemStorage"},
    "staticfiles": {"BACKEND": "django.contrib.staticfiles.storage.ManifestStaticFilesStorage"},
}
