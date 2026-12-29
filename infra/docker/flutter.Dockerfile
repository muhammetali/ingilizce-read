# Draws the pictures of the components. On macOS the system draws the letters, a little differently in every version;
# here Flutter draws them itself, so a picture is the same on every machine.
FROM debian:trixie-slim
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl git rsync unzip xz-utils \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --uid 10001 --create-home app \
    && install -d -o app -g app /flutter /work
USER app
ENV PATH=/flutter/bin:$PATH PUB_CACHE=/work/pub-cache FLUTTER_SUPPRESS_ANALYTICS=true
# The version of .fvmrc.
ARG FLUTTER_VERSION
RUN git clone --quiet --depth 1 --branch "$FLUTTER_VERSION" https://github.com/flutter/flutter.git /flutter \
    && flutter precache --universal --no-android --no-ios --no-web --no-macos --no-linux --no-windows --no-fuchsia \
    && flutter --version
WORKDIR /work
