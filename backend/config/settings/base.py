"""Settings every environment shares. Environment variables are read here and in the sibling modules only."""

from pathlib import Path

from config import env

BASE_DIR = Path(__file__).resolve().parents[2]

SECRET_KEY = env.required("SECRET_KEY")
DEBUG = False
ALLOWED_HOSTS = env.items("ALLOWED_HOSTS")
ADMIN_PATH = env.optional("ADMIN_PATH", "admin")
APP_VERSION = env.optional("APP_VERSION", "unknown")

INSTALLED_APPS = [
    "django.contrib.admin",
    "django.contrib.auth",
    "django.contrib.contenttypes",
    "django.contrib.sessions",
    "django.contrib.messages",
    "django.contrib.staticfiles",
    "apps.core",
    "apps.curriculum",
    "apps.content",
    "apps.assessment",
    "apps.audio",
    "apps.pipeline",
    "apps.publishing",
    "apps.review",
    "apps.remote_config",
    "apps.api",
]

MIDDLEWARE = [
    "django.middleware.security.SecurityMiddleware",
    "django.contrib.sessions.middleware.SessionMiddleware",
    "django.middleware.common.CommonMiddleware",
    "django.middleware.csrf.CsrfViewMiddleware",
    "django.contrib.auth.middleware.AuthenticationMiddleware",
    "django.contrib.messages.middleware.MessageMiddleware",
    "django.middleware.clickjacking.XFrameOptionsMiddleware",
]

ROOT_URLCONF = "config.urls"
CSRF_FAILURE_VIEW = "apps.core.views.csrf_failure"

TEMPLATES = [
    {
        "BACKEND": "django.template.backends.django.DjangoTemplates",
        "APP_DIRS": True,
        "OPTIONS": {
            "context_processors": [
                "django.template.context_processors.request",
                "django.contrib.auth.context_processors.auth",
                "django.contrib.messages.context_processors.messages",
            ],
        },
    },
]

DATABASES = {"default": env.database("DATABASE_URL")}
DEFAULT_AUTO_FIELD = "django.db.models.BigAutoField"

AUTH_PASSWORD_VALIDATORS = [
    {"NAME": f"django.contrib.auth.password_validation.{name}"}
    for name in (
        "UserAttributeSimilarityValidator",
        "MinimumLengthValidator",
        "CommonPasswordValidator",
        "NumericPasswordValidator",
    )
]

# The language of the admin panel, not of any course.
LANGUAGE_CODE = "tr"  # ssot-ok: the language of the admin panel, not of a course
TIME_ZONE = "Europe/Istanbul"
USE_TZ = True

STATIC_URL = "static/"

# Working files (sentence sounds, intermediate results) stay private; published files are served as they are.
WORK_STORAGE_DIR = Path(env.required("WORK_STORAGE_DIR"))
PUBLISH_STORAGE = env.choice("PUBLISH_STORAGE", {"filesystem", "s3"})
if PUBLISH_STORAGE == "filesystem":
    PUBLISH_DIR = Path(env.required("PUBLISH_DIR"))
else:
    PUBLISH_S3_ENDPOINT = env.required("PUBLISH_S3_ENDPOINT")
    PUBLISH_S3_BUCKET = env.required("PUBLISH_S3_BUCKET")
    PUBLISH_S3_ACCESS_KEY = env.required("PUBLISH_S3_ACCESS_KEY")
    PUBLISH_S3_SECRET_KEY = env.required("PUBLISH_S3_SECRET_KEY")
CONTENT_PUBLIC_BASE_URL = env.required("CONTENT_PUBLIC_BASE_URL").rstrip("/")

LLM_PROVIDER = env.choice("LLM_PROVIDER", {"anthropic", "fake", "manual"})
if LLM_PROVIDER == "anthropic":
    LLM_MODEL = env.required("LLM_MODEL")
    LLM_EFFORT = env.choice("LLM_EFFORT", {"low", "medium", "high", "xhigh", "max"})
    ANTHROPIC_API_KEY = env.required("ANTHROPIC_API_KEY")
else:
    LLM_MODEL, LLM_EFFORT = LLM_PROVIDER, ""

# Base forms, parts of speech and grammar. "fake" knows the sentences of the example stories only.
PARSER_PROVIDER = env.choice("PARSER_PROVIDER", {"spacy", "fake"})

# Who speaks is a value of each voice. The image of the worker says where it has the files of the voice model.
KOKORO_MODEL_DIR = env.optional("KOKORO_MODEL_DIR")

LOGGING = {
    "version": 1,
    "disable_existing_loggers": False,
    "formatters": {"line": {"format": "{asctime} {levelname} {name} {message}", "style": "{"}},
    "handlers": {"console": {"class": "logging.StreamHandler", "stream": "ext://sys.stdout", "formatter": "line"}},
    "root": {"handlers": ["console"], "level": "INFO"},
    # It warns about every "of the", which is spoken as one word.
    "loggers": {"phonemizer": {"level": "ERROR"}},
}
