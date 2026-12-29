#!/bin/sh
# Usage: tools/pictures.sh [--update]
# Compares the components with their pictures in packages/design_system/example/test/goldens; --update takes new ones.
# Runs in the container of infra/docker/flutter.Dockerfile, on a copy: the package lists of the computer name folders
# that the container does not have. What differs is left in test/failures.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
showcase=packages/design_system/example
version=$(sed -n 's/.*"flutter": *"\([^"]*\)".*/\1/p' "$root/.fvmrc")

docker build -q -t litline-flutter --build-arg "FLUTTER_VERSION=$version" \
  -f "$root/infra/docker/flutter.Dockerfile" "$root/infra/docker" >/dev/null

out=$root/.dart_tool/pictures
rm -rf "$out"
mkdir -p "$out"
status=0
docker run --rm -v "$root:/repo:ro" -v litline-flutter:/work -e "UPDATE=${1:-}" -e "SHOWCASE=$showcase" litline-flutter \
  sh -euc '
    mkdir -p repo && cd repo
    rsync -a --delete --exclude .dart_tool --exclude build --exclude ios --exclude android --exclude failures \
      /repo/pubspec.yaml /repo/pubspec.lock /repo/analysis_options.yaml /repo/packages ./
    for member in mobile spike/reader_app; do mkdir -p "$member"; cp "/repo/$member/pubspec.yaml" "$member/"; done
    flutter pub get --enforce-lockfile >&2
    cd "$SHOWCASE"
    status=0
    flutter test --no-pub --run-skipped --tags pictures ${UPDATE:+--update-goldens} >&2 || status=$?
    tar -cf - test/goldens $([ -d test/failures ] && echo test/failures)
    exit $status
  ' >"$out/pictures.tar" || status=$?

rm -rf "$root/$showcase/test/failures"
if [ $status = 0 ]; then folder=test/goldens; else folder=test/failures; fi
if [ $status != 0 ] || [ "${1:-}" = --update ]; then
  tar -xf "$out/pictures.tar" -C "$root/$showcase" "$folder" 2>/dev/null || true
fi
exit $status
