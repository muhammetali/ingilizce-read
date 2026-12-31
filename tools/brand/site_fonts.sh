#!/bin/sh
# Usage: tools/brand/site_fonts.sh
# Writes the fonts of the site from those of the app.
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
docker build -q -t litline-brand "$root/tools/brand" >/dev/null
docker run --rm -v "$root:/repo" -w /repo -e PYTHONDONTWRITEBYTECODE=1 litline-brand python tools/brand/make_site_fonts.py
