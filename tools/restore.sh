#!/bin/sh
# Usage: tools/restore.sh BACKUP
# Puts a backup of tools/backup.sh in the place of the database and the files of this environment.
# What is there now is saved first, next to the backup. ANSWER=yes skips the question.
set -eu
backup=$(cd "$1" && pwd)
tools=$(cd "$(dirname "$0")" && pwd)
cd "${ENVIRONMENT:-$tools/..}" # as in backup.sh
compose() { docker compose --progress quiet "$@"; }
(cd "$backup" && sha256sum --check --quiet SHA256SUMS)

echo "The database and the files of this environment will be replaced by $backup."
if [ "${ANSWER:-}" != yes ]; then
  printf 'Type yes to go on: '
  read -r ANSWER
  [ "$ANSWER" = yes ] || exit 1
fi
echo "Saving what is there now:"
"$tools/backup.sh" "$(dirname "$backup")"
trap 'echo "Not finished. What was there before is in the folder named above." >&2' EXIT

running=$(compose ps --status running --services | grep -xE 'web|worker|caddy' | tr '\n' ' ') || true
# shellcheck disable=SC2086 # several names
[ -z "$running" ] || compose stop $running

compose exec -T postgres sh -euc '
  dropdb -U "$POSTGRES_USER" --maintenance-db=postgres --force --if-exists "$POSTGRES_DB"
  createdb -U "$POSTGRES_USER" --maintenance-db=postgres "$POSTGRES_DB"
  pg_restore -U "$POSTGRES_USER" -d "$POSTGRES_DB" --no-owner --exit-on-error
' <"$backup/database.dump"
compose run --rm -T --no-deps --quiet-build web sh -euc '
  find /data/work /data/publish -mindepth 1 -delete
  tar -C /data -xzf -
' <"$backup/files.tar.gz"
# The backup may come from older code.
compose run --rm -T --quiet-build web sh -euc '
  python manage.py migrate --verbosity 0
  python manage.py check_files
'
# shellcheck disable=SC2086
[ -z "$running" ] || compose up -d --wait $running
trap - EXIT
echo "Restored."
