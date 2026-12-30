# Built with backend/ as its context. `dev` is what Docker Compose runs here: the code is mounted over /app. `live` is
# what runs on the server: the code is part of the image, and what only a developer needs is not.
FROM ghcr.io/astral-sh/uv:0.14.0 AS uv

FROM python:3.14-slim AS base
# The environment lives outside /app, so mounting the code does not hide it.
ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    UV_PROJECT_ENVIRONMENT=/opt/venv \
    UV_PYTHON_DOWNLOADS=never \
    UV_LINK_MODE=copy \
    UV_NO_CACHE=1 \
    RUFF_NO_CACHE=true \
    PATH=/opt/venv/bin:$PATH
COPY --from=uv /uv /usr/local/bin/uv
# New volumes take over the owner of these folders.
RUN useradd --uid 10001 --create-home app && install -d -o app -g app /data/work /data/publish /data/status
WORKDIR /app
COPY pyproject.toml uv.lock ./
RUN uv sync --locked --no-dev

FROM base AS dev
# Encodes the sounds of the stories.
RUN apt-get update && apt-get install -y --no-install-recommends ffmpeg && rm -rf /var/lib/apt/lists/*
RUN uv sync --locked
USER app
CMD ["python", "manage.py", "runserver", "0.0.0.0:8000"]

FROM base AS live
RUN uv sync --locked --no-dev --group server
COPY . .
# The settings want a value for every name; none of these is used or kept.
RUN export DJANGO_SETTINGS_MODULE=config.settings.prod SECRET_KEY=- ALLOWED_HOSTS=- ADMIN_PATH=- \
      DATABASE_URL=postgres://-/- WORK_STORAGE_DIR=/data/work PUBLISH_STORAGE=filesystem PUBLISH_DIR=/data/publish \
      CONTENT_PUBLIC_BASE_URL=- LLM_PROVIDER=fake PARSER_PROVIDER=fake \
  && python manage.py collectstatic --noinput \
  && gunicorn --check-config -c python:config.gunicorn config.wsgi
USER app
CMD ["gunicorn", "-c", "python:config.gunicorn", "config.wsgi"]
