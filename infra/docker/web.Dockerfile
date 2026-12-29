# Built with backend/ as its context. `dev` is what Docker Compose runs: the code is mounted over /app.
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
RUN useradd --uid 10001 --create-home app && install -d -o app -g app /data/work /data/publish
WORKDIR /app
COPY pyproject.toml uv.lock ./
RUN uv sync --locked --no-dev

FROM base AS dev
# Encodes the sounds of the stories.
RUN apt-get update && apt-get install -y --no-install-recommends ffmpeg && rm -rf /var/lib/apt/lists/*
RUN uv sync --locked
USER app
CMD ["python", "manage.py", "runserver", "0.0.0.0:8000"]
