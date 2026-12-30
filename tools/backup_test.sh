#!/bin/sh
# Backs an environment up, throws it away and restores it, in a Compose project of its own.
set -eu
cd "$(dirname "$0")/.."
export COMPOSE_PROJECT_NAME=litline-backup-test
compose() { docker compose --progress quiet "$@"; }
in_web() { compose run --rm -T --quiet-build web "$@"; }
fail() { echo "FAILED: $1" >&2; exit 1; }
folder=$(mktemp -d)
finish() {
  compose down --volumes --timeout 1
  rm -rf "$folder"
}
trap finish EXIT
compose down --volumes --timeout 1 # what an interrupted run left behind

# Everything the environment holds, as one text.
contents() {
  in_web sh -euc '
    python manage.py dumpdata --natural-foreign
    find /data/work /data/publish -type f -exec sha256sum {} + | sort'
}

in_web sh -euc 'python manage.py migrate --verbosity 0 && python manage.py shell -v 0' <<'PYTHON'
from apps.publishing.services import publish_course
from apps.publishing.tests.factories import make_course, make_course_unit, make_ready_story
course = make_course()
make_ready_story(course, make_course_unit(course))
publish_course(course)
PYTHON
compose up -d --wait web
contents >"$folder/before"
grep -q "/data/publish/v1/courses.json" "$folder/before" || fail "there is nothing to back up"
grep -q "/data/work/" "$folder/before" || fail "there are no sounds to back up"

tools/backup.sh "$folder/backups"
backup=$(find "$folder/backups" -mindepth 1 -maxdepth 1)
[ -d "$backup" ] || fail "one backup was expected, found: $backup"
for document in CLAUDE.md plan; do # only on the computer of the developer
  [ ! -e "$document" ] || tar -tzf "$backup/documents.tar.gz" | grep "^$document" >/dev/null || fail "no $document"
done
[ "$(compose ps --status running --services | sort | tr '\n' ' ')" = "postgres web " ] || fail "the services do not run on"

if echo no | tools/restore.sh "$backup"; then fail "restored without a yes"; fi
cp -R "$backup" "$folder/damaged"
echo x >>"$folder/damaged/files.tar.gz"
if ANSWER=yes tools/restore.sh "$folder/damaged"; then fail "restored a damaged backup"; fi
contents | diff "$folder/before" - >/dev/null || fail "a refused backup changed something"

compose down --volumes --timeout 1
ANSWER=yes tools/restore.sh "$backup"
contents | diff "$folder/before" - >/dev/null || fail "the environment is not the same as before"
echo "The environment came back from its backup."
