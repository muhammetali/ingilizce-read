# Renders the app icons and launch images from the brand drawings, and cuts the fonts of the site.
FROM python:3.13-slim
RUN apt-get update && apt-get install -y --no-install-recommends librsvg2-bin && rm -rf /var/lib/apt/lists/*
RUN pip install --no-cache-dir fonttools==4.69.1 brotli==1.2.0 uharfbuzz==0.57.0 pillow==13.0.0
