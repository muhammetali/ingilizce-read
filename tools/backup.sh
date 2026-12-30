#!/bin/sh
# Usage: tools/backup.sh FOLDER
# Writes the database and the files of this environment into a new folder below FOLDER, named after the time, together
# with the documents that are only on this computer.
# The new folder appears only when everything in it has been checked. The secrets in .env are not part of it.
set -eu
umask 077 # the database knows the users of the panel
mkdir -p "$1"
parent=$(cd "$1" && pwd)
cd "$(dirname "$0")/.."
compose() { docker compose --progress quiet "$@"; }

name=$(date +%Y-%m-%d-%H%M%S)
draft=$parent/.$name
mkdir "$draft"
paused=
finish() {
  # shellcheck disable=SC2086 # several names
  [ -z "$paused" ] || compose unpause $paused
  rm -rf "$draft"
}
trap finish EXIT
trap 'exit 1' INT TERM

compose up -d --wait postgres
# Nobody writes for these seconds, so that the database and the files tell the same story.
paused=$(compose ps --status running --services | grep -xE 'web|worker' | tr '\n' ' ') || true
# shellcheck disable=SC2086
[ -z "$paused" ] || compose pause $paused

compose exec -T postgres sh -c 'pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" --format=custom' >"$draft/database.dump"
compose run --rm -T --no-deps --quiet-build web tar -C /data -czf - work publish >"$draft/files.tar.gz"
git rev-parse HEAD >"$draft/code-version.txt"
# Not in the repository. Nothing puts them back by itself: whoever restores looks which version is the newer one.
for document in CLAUDE.md plan; do
  [ ! -e "$document" ] || echo "$document"
done | tar -czf "$draft/documents.tar.gz" -T -

compose exec -T postgres pg_restore --list <"$draft/database.dump" >/dev/null
tar -tzf "$draft/files.tar.gz" >/dev/null
tar -tzf "$draft/documents.tar.gz" >/dev/null
(cd "$draft" && shasum -a 256 database.dump files.tar.gz documents.tar.gz code-version.txt >SHA256SUMS)
mv "$draft" "$parent/$name"
du -sh "$parent/$name"
