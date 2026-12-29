FROM python:3.13-slim
WORKDIR /spike
RUN apt-get update && apt-get install -y --no-install-recommends ffmpeg && rm -rf /var/lib/apt/lists/*
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
# The source folder is mounted; keep it free of compiled files.
ENV PYTHONDONTWRITEBYTECODE=1
