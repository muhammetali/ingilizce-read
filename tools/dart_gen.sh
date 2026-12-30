#!/bin/sh
# Usage: tools/dart_gen.sh [--check]
# Writes the app's generated Dart files: its texts, the code of its database and the saved form of the current schema.
# With --check it does so in a copy and fails when a file of the app is not what the generators give now. The app itself
# is not touched, because other checks read it at the same time.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
FLUTTER=${FLUTTER:-fvm flutter}
DART=${DART:-fvm dart}
outputs="lib/l10n/generated lib/core/database/database.g.dart lib/core/database/database.steps.dart drift_schemas \
  test/drift/app_database/generated"

generate() {
  $FLUTTER gen-l10n >/dev/null
  $DART run build_runner build >"$1" 2>&1 || { cat "$1"; exit 1; }
  $DART run drift_dev make-migrations >"$1" 2>&1 || { cat "$1"; exit 1; }
  # shellcheck disable=SC2086
  $DART format $outputs >/dev/null
}

mkdir -p "$root/.dart_tool"
if [ "${1:-}" != --check ]; then
  cd "$root/mobile"
  generate "$root/.dart_tool/dart_gen.log"
  exit
fi

# The copy stays, so that the generators need to be compiled only once.
copy=$root/.dart_tool/gen_check
mkdir -p "$copy"
rsync -a --delete --exclude .dart_tool --exclude build --exclude ios --exclude android --exclude assets \
  "$root/pubspec.yaml" "$root/pubspec.lock" "$root/analysis_options.yaml" "$root/mobile" "$root/packages" "$copy/"
mkdir -p "$copy/spike/reader_app"
cp "$root/spike/reader_app/pubspec.yaml" "$copy/spike/reader_app/"
cd "$copy/mobile"
$FLUTTER pub get --offline --enforce-lockfile >/dev/null
generate "$copy/dart_gen.log"
status=0
for output in $outputs; do
  diff -ru "$root/mobile/$output" "$output" || status=1
done
[ $status = 0 ] || echo "Run 'make gen'."
exit $status
