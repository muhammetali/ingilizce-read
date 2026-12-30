# Built on the image of the `web` service, with a browser for the tests of the pages that have a script.
FROM web AS browser
USER root
ENV PLAYWRIGHT_BROWSERS_PATH=/opt/browsers
ENV TEST_DATABASE=test_litline_browser
RUN uv sync --locked --group browser \
    && playwright install --with-deps --only-shell chromium \
    && rm -rf /var/lib/apt/lists/*
USER app
CMD ["pytest", "-q", "-m", "browser"]
