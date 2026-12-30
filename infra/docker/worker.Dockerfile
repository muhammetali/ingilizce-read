# Built on the image of the `web` service, the developer's or the live one: the same Python, packages and user, and what
# the production of stories needs.

# The files of the voice model never change; the checksums make sure of it. Nothing is downloaded while the worker runs.
FROM scratch AS voices
ADD --checksum=sha256:beb0d1848dee9a49da392cc3df26958d46cfa35d321edf434f52949153f0df3a \
    https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.1/kokoro-v1.0.onnx /model.onnx
ADD --checksum=sha256:bca610b8308e8d99f32e6fe4197e7ec01679264efed0cac9140fe9c29f1fbf7d \
    https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.1/voices-v1.0.bin /voices.bin

FROM web AS worker
USER root
ENV KOKORO_MODEL_DIR=/opt/kokoro
# The library that runs the model would tell its maker how it is used.
ENV ORT_DISABLE_TELEMETRY=1
COPY --link --from=voices --chmod=0755 / /opt/kokoro/
# Encodes the sounds of the stories. The image of the developer has it already.
RUN command -v ffmpeg || (apt-get update && apt-get install -y --no-install-recommends ffmpeg && rm -rf /var/lib/apt/lists/*)
# --inexact: what the image below has stays, with or without the packages of the developer.
RUN uv sync --locked --inexact --no-dev --group llm --group language --group speech
USER app
CMD ["python", "manage.py", "run_worker"]
