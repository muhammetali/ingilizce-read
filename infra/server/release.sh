#!/bin/sh
# Runs on the live server and touches nothing outside of the folder of Litline and of the Compose project `litline`.
# tools/deploy.sh brings it there. The folder holds .env, the files of each version in releases/VERSION/ (this script
# among them), dumps of the database, and the names of the version that runs and of the one before it.
#
#   release.sh prepare   make .env, if there is none; it has to be looked through before the first deploy
#   release.sh deploy    run this version; when it does not work, the one before goes on
#   release.sh rollback  back to the version before; the database stays as it is
#   release.sh backup    save the database and the files in a new folder below backups/
#   release.sh restore BACKUP   put a backup in the place of what is there now, which is saved first
#   release.sh schedule  make a backup every night from now on, in backups/nightly/
#   release.sh nightly   the backup of the night; the newest fourteen stay
#   release.sh status    what runs
#   release.sh site      print the site for the nginx of the server
#   release.sh remove    stop and remove the containers and the timer; the stories, the database and the backups stay
set -eu
umask 077
files=$(cd "$(dirname "$0")" && pwd)
version=$(basename "$files")
cd "$files/../.."

value() { sed -n "s/^$1=//p" .env; }
# compose VERSION ARGUMENTS...
compose() {
  APP_VERSION=$1
  export APP_VERSION
  shift
  docker compose --progress quiet --project-directory . -f "releases/$APP_VERSION/docker-compose.prod.yml" "$@"
}
running() { cat current 2>/dev/null || true; }
fail() {
  echo "$1" >&2
  exit 1
}

# The law wants the texts of the site to say who is responsible for them.
check_site() {
  [ -z "$(value SITE_HOST)" ] || { [ -n "$(value SITE_OWNER)" ] && [ -n "$(value SITE_CONTACT)" ]; } ||
    fail "The site needs SITE_OWNER and SITE_CONTACT in .env."
}

prepare() {
  cp "$files/.env.example" .env.example
  sh "$files/make_env.sh" .
}

# The version that answers, asked the way the nginx of the server asks.
answering() {
  curl -fsS -m 5 -H "Host: $(value API_HOST)" -H "X-Forwarded-Proto: https" "http://127.0.0.1:$(value PORT)/v1/health" |
    sed -n 's/.*"version": *"\([^"]*\)".*/\1/p'
}

# The new version has to answer next to the old one before that one goes.
try_out() {
  docker rm -f litline-candidate >/dev/null 2>&1 || true
  compose "$1" run -d --no-deps --name litline-candidate web >/dev/null
  tries=0
  until [ "$(docker inspect -f '{{.State.Health.Status}}' litline-candidate)" = healthy ]; do
    tries=$((tries + 1))
    if [ "$tries" -ge 60 ] || [ "$(docker inspect -f '{{.State.Status}}' litline-candidate)" = exited ]; then
      docker logs --tail 20 litline-candidate >&2
      return 1
    fi
    sleep 1
  done
  docker rm -f litline-candidate >/dev/null
}

# One after the other: all at once, Compose would stop them all before it starts the first. The proxy goes on with the
# published files meanwhile, and holds a question for the web server until that is back.
switch_to() {
  compose "$1" up -d --wait --no-deps postgres
  compose "$1" up -d --wait --no-deps web
  compose "$1" up -d --wait --no-deps caddy
  compose "$1" up -d --wait --remove-orphans
  [ "$(answering)" = "$1" ]
}

# What to do when a new version does not work.
go_back() {
  trap - EXIT
  docker rm -f litline-candidate >/dev/null 2>&1 || true
  if [ -n "$old" ]; then
    echo "Version $new does not work; $old goes on." >&2
    switch_to "$old"
    [ -z "$dump" ] || echo "The database as it was before: $dump" >&2
  else
    echo "Version $new does not work." >&2
    compose "$new" down
  fi
  exit 1
}

deploy() {
  new=$version
  old=$(running)
  dump=
  [ -e .env ] || fail "There is no .env yet: release.sh prepare"
  prepare
  examples=$(sed -n '/^[A-Z_]*=.*example/s/=.*//p' .env | tr '\n' ' ')
  [ -z "$examples" ] || fail "Still examples in .env: $examples"
  check_site
  compose "$new" pull --quiet
  compose "$new" up -d --wait postgres

  if [ -n "$old" ]; then
    mkdir -p dumps
    dump=dumps/$(date +%Y-%m-%d-%H%M%S)-$old.dump
    compose "$old" exec -T postgres pg_dump -U litline -d litline --format=custom >"$dump.part"
    mv "$dump.part" "$dump"
    # The names begin with the time: the ten newest stay.
    find dumps -name '*.dump' | sort -r | tail -n +11 | while read -r file; do rm "$file"; done
  fi

  trap go_back EXIT
  compose "$new" run --rm -T --no-deps web python manage.py check --deploy --fail-level WARNING
  [ -z "$old" ] || compose "$old" stop worker
  # The seeds only add what is missing, such as a new setting of the app.
  compose "$new" run --rm -T --no-deps web sh -euc '
    python manage.py migrate --verbosity 0
    for seed in seed_curriculum seed_voices seed_remote_config; do python manage.py "$seed" >/dev/null; done
  '
  try_out "$new"
  switch_to "$new"
  trap - EXIT

  [ -z "$old" ] || [ "$new" = "$old" ] || echo "$old" >previous
  echo "$new" >current
  tidy
  echo "Version $new runs."
}

# Removes the files and images of our versions that are neither this one nor the one before.
tidy() {
  kept=$(running; cat previous 2>/dev/null || true)
  for folder in releases/*/; do
    name=$(basename "$folder")
    echo "$kept" | grep -qxF "$name" || rm -r "releases/$name"
  done
  docker image ls --format '{{.Repository}}:{{.Tag}}' | grep -F "$(value IMAGES)/" | while read -r image; do
    echo "$kept" | grep -qxF "${image##*:}" || docker image rm "$image" >/dev/null
  done
}

rollback() {
  [ -s previous ] || fail "There is no version before this one."
  new=$(cat previous)
  old=$(running)
  dump=
  trap go_back EXIT
  switch_to "$new"
  trap - EXIT
  echo "$old" >previous
  echo "$new" >current
  echo "Version $new runs again."
}

# The same scripts as on the computer of the developer, for the environment here.
with_environment() {
  APP_VERSION=$(running)
  [ -n "$APP_VERSION" ] || fail "Nothing runs yet."
  export APP_VERSION VERSION="$APP_VERSION" ENVIRONMENT="$PWD" COMPOSE_ENV_FILES="$PWD/.env" \
    COMPOSE_FILE="$PWD/releases/$APP_VERSION/docker-compose.prod.yml"
  "$@"
}

nightly() {
  with_environment "$files/backup.sh" backups/nightly
  # The names begin with the time.
  find backups/nightly -mindepth 1 -maxdepth 1 -name '2*' | sort -r | tail -n +15 | while read -r folder; do
    rm -r "$folder"
  done
  # GitHub asks for this every morning (.github/workflows/backup.yml) and writes an e-mail when it is old.
  compose "$(running)" exec -T web sh -euc 'date -u +%Y-%m-%dT%H:%M:%SZ >/data/status/new; mv /data/status/new /data/status/backup'
}

# A timer of this user, so that nothing of the system changes.
units=$HOME/.config/systemd/user
schedule() {
  mkdir -p "$units"
  cp "$files/litline-backup.service" "$files/litline-backup.timer" "$units/"
  systemctl --user daemon-reload
  systemctl --user enable --now litline-backup.timer
  systemctl --user list-timers --no-pager litline-backup.timer
}
remove() {
  if [ -e "$units/litline-backup.timer" ]; then
    systemctl --user disable --now litline-backup.timer
    rm "$units/litline-backup.service" "$units/litline-backup.timer"
    systemctl --user daemon-reload
  fi
  compose "$(running)" down
}

trap 'exit 1' INT TERM HUP
case ${1:-} in
  deploy | rollback | backup | restore | remove)
    exec 9>.lock
    flock -n 9 || fail "Another release or a backup is under way."
    ;;
  nightly)
    exec 9>.lock
    flock -w 900 9 || fail "A release has been under way for a quarter of an hour."
    ;;
esac
case ${1:-} in
  prepare) prepare ;;
  deploy) deploy ;;
  rollback) rollback ;;
  backup) with_environment "$files/backup.sh" backups ;;
  restore) with_environment "$files/restore.sh" "${2:?which backup}" ;;
  schedule) schedule ;;
  nightly) nightly ;;
  status)
    echo "current: $(running), previous: $(cat previous 2>/dev/null || echo none)"
    compose "$(running)" ps
    ;;
  site)
    check_site
    sed "$(for name in API_HOST CONTENT_HOST SITE_HOST PORT CERTIFICATE_FILE CERTIFICATE_KEY_FILE; do
      printf 's|@%s@|%s|g;' "$name" "$(value "$name")"
    done)" "$files/nginx.conf"
    ;;
  remove) remove ;;
  *) fail "$(sed -n 's/^#   \(release.*\)/\1/p' "$0")" ;;
esac
