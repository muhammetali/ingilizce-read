FROM python:3.13-slim
WORKDIR /spike
RUN apt-get update && apt-get install -y --no-install-recommends ffmpeg && rm -rf /var/lib/apt/lists/*
COPY requirements-tts.txt .
RUN pip install --no-cache-dir -r requirements-tts.txt
