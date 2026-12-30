# Built on the image of the `web` service: the same Python, packages and user, and what the production of stories needs.

# The files of the voice model never change; the checksums make sure of it. Nothing is downloaded while the worker runs.
FROM scratch AS voices
ADD --checksum=sha256:beb0d1848dee9a49da392cc3df26958d46cfa35d321edf434f52949153f0df3a \
    https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.1/kokoro-v1.0.onnx /model.onnx
ADD --checksum=sha256:bca610b8308e8d99f32e6fe4197e7ec01679264efed0cac9140fe9c29f1fbf7d \
    https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.1/voices-v1.0.bin /voices.bin

FROM web AS worker
USER root
ENV KOKORO_MODEL_DIR=/opt/kokoro
COPY --link --from=voices --chmod=0755 / /opt/kokoro/
RUN uv sync --locked --group llm --group language --group speech
USER app
CMD ["python", "manage.py", "run_worker"]
