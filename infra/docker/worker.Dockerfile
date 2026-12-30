# Built on the image of the `web` service: the same Python, packages and user, and what the production of stories needs.
FROM web AS worker
USER root
RUN uv sync --locked --group llm --group language
USER app
CMD ["python", "manage.py", "run_worker"]
