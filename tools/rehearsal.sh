#!/bin/sh
# Usage: tools/rehearsal.sh   (`make rehearsal` builds the images of the live server first)
# Plays the whole life of the live server through on a pretend one: the first version, one that does not work, the next
# one, the way back, a restart of the machine and the removal. A neighbour on the same server is asked all the time and
# must not notice any of it. Everything is thrown away at the end, unless KEEP=1.
set -eu
cd "$(dirname "$0")/.."
images=${IMAGES:?the images to try, for example litline-live}
tag=${APP_VERSION:?their version}
name=litline-rehearsal
work=$(mktemp -d)
say() { echo "== $(date +%M:%S) $*"; }
fail() {
  echo "FAILED: $*" >&2
  exit 1
}
remove() {
  docker rm -f -v "$name-server" "$name-registry" >/dev/null 2>&1 || true
  docker network rm "$name" >/dev/null 2>&1 || true
}
finish() {
  if [ -n "${KEEP:-}" ]; then
    echo "The server stays for a look: ssh -F $work/ssh_config $name; the next run removes it."
    return
  fi
  remove
  rm -rf "$work"
}
trap finish EXIT
trap 'exit 1' INT TERM
remove # what an interrupted run left behind
docker build -q -t "$name-server" -f infra/rehearsal/server.Dockerfile infra/rehearsal >/dev/null

as_root() { docker exec -i "$name-server" "$@"; }
SSH="ssh -F $work/ssh_config"
SERVER=$name
export SSH SERVER
as_deployer() { $SSH "$SERVER" "$@"; }

say "A server, and a registry that stands for the one on the internet"
docker network create "$name" >/dev/null
docker run -d --name "$name-registry" --network "$name" --network-alias registry -p "127.0.0.1:5057:5000" registry:3 >/dev/null
# A port of its own choice would be one that Docker Desktop cannot push to.
registry=localhost:5057
until curl -fs "http://$registry/v2/" >/dev/null; do sleep 0.2; done
push() { # LOCAL NAME
  docker tag "$1" "$registry/$2"
  docker push -q "$registry/$2" >/dev/null
  docker image rm "$registry/$2" >/dev/null
}
# Three versions: what runs first, one whose web server does not start, and the next one.
printf 'ARG FROM\nFROM $FROM\nUSER root\nRUN rm config/wsgi.py\nUSER app\n' |
  docker build -q -t "$name:broken" --build-arg FROM="$images/web:$tag" - >/dev/null
for version in first second broken; do
  web=$images/web:$tag
  [ "$version" != broken ] || web=$name:broken
  push "$web" "litline/web:$version"
  push "$images/worker:$tag" "litline/worker:$version"
  push "$images/caddy:$tag" "litline/caddy:$version"
done
docker image rm "$name:broken" >/dev/null
push postgres:18-alpine library/postgres:18-alpine
push caddy:2-alpine library/caddy:2-alpine

ssh-keygen -q -t ed25519 -N '' -f "$work/key"
docker run -d --privileged --name "$name-server" --hostname server --network "$name" -p 127.0.0.1::22 \
  "$name-server" >/dev/null
address=$(docker port "$name-server" 22)
# sshd starts after the processes have moved to a cgroup of their own; no command can be run in the container meanwhile.
until ssh-keyscan -T 2 -p "${address##*:}" "${address%:*}" 2>/dev/null | grep -q ssh-; do sleep 0.2; done
as_root sh -c 'install -m 600 -o deployer -g deployer /dev/stdin ~deployer/.ssh/authorized_keys' <"$work/key.pub"
cat >"$work/ssh_config" <<CONFIG
Host $name
  HostName ${address%:*}
  Port ${address##*:}
  User deployer
  IdentityFile $work/key
  IdentitiesOnly yes
  StrictHostKeyChecking no
  UserKnownHostsFile /dev/null
  LogLevel ERROR
CONFIG
until as_root docker info >/dev/null 2>&1; do sleep 0.5; done
as_root docker run -d --name neighbour-web-1 --restart unless-stopped -p 127.0.0.1:3002:80 caddy:2-alpine \
  caddy respond --listen :80 neighbour >/dev/null 2>&1

# Asks a site from inside the server: ask NAME PATH [curl options]
ask() {
  host=$1
  path=$2
  shift 2
  as_root curl -ks -m 10 --resolve "$host:443:127.0.0.1" --resolve "$host:80:127.0.0.1" "$@" "https://$host$path"
}
status() { ask "$1" "$2" -o /dev/null -w '%{http_code}'; }
expect() { # WHAT GOT WANTED
  [ "$2" = "$3" ] || fail "$1: got '$2', expected '$3'"
  echo "   ok  $1"
}
until [ "$(ask neighbour.example /)" = neighbour ]; do sleep 0.2; done
# Five times a second: whatever is not the answer of the neighbour is written down.
as_root sh -c 'while :; do
  curl -ks -m 2 --resolve neighbour.example:443:127.0.0.1 https://neighbour.example/ | grep -qx neighbour || date +%T >>/tmp/neighbour-failed
  echo >>/tmp/neighbour-asked
  sleep 0.2
done' >/dev/null 2>&1 &
snapshot() { as_deployer sh -s <infra/server/snapshot.sh >"$work/$1"; }
compare() { # BEFORE AFTER
  docker compose run --rm -T --no-deps --quiet-build -v "$PWD:/repo:ro" -v "$work:/work:ro" -w /repo web \
    python tools/compare_snapshots.py "/work/$1" "/work/$2" --port 8300 --site api.test --site content.test --site site.test 2>/dev/null
}
snapshot before
grep -q "neighbour.example 200" "$work/before" || fail "the snapshot does not see the neighbour"

say "The first version"
tools/deploy.sh first prepare
if tools/deploy.sh first deploy 2>"$work/refused"; then fail "deployed with the examples of .env"; fi
grep -q "Still examples in .env: API_HOST CONTENT_HOST CERTIFICATE_FILE CERTIFICATE_KEY_FILE IMAGES" "$work/refused" || fail "$(cat "$work/refused")"
as_deployer 'cd litline && sed -i \
  -e "s|^API_HOST=.*|API_HOST=api.test|" -e "s|^CONTENT_HOST=.*|CONTENT_HOST=content.test|" \
  -e "s|^SITE_HOST=.*|SITE_HOST=site.test|" -e "s|^SITE_OWNER=.*|SITE_OWNER=Someone Else|" \
  -e "s|^IMAGES=.*|IMAGES=registry:5000/litline|" \
  -e "s|^CERTIFICATE_FILE=.*|CERTIFICATE_FILE=/etc/ssl/certs/rehearsal.pem|" \
  -e "s|^CERTIFICATE_KEY_FILE=.*|CERTIFICATE_KEY_FILE=/etc/ssl/private/rehearsal.key|" .env'
if tools/deploy.sh first deploy 2>"$work/refused"; then fail "deployed a site without the address of its owner"; fi
grep -q "The site needs SITE_OWNER and SITE_CONTACT" "$work/refused" || fail "$(cat "$work/refused")"
as_deployer 'cd litline && sed -i "s|^SITE_CONTACT=.*|SITE_CONTACT=someone@site.test|" .env'
tools/deploy.sh first deploy

on_server() { as_deployer "litline/releases/first/release.sh $1"; }
# What the owner of the live server does by hand, with the password that only they know.
open_site() {
  on_server 'site >litline/site.conf'
  as_root sh -euc 'install -m 644 ~deployer/litline/site.conf /etc/nginx/sites-available/litline.example
    ln -s /etc/nginx/sites-available/litline.example /etc/nginx/sites-enabled/
    nginx -t -q
    nginx -s reload'
}
in_live() { # SERVICE COMMAND...
  service=$1
  shift
  as_root docker exec -i "litline-$service-1" "$@"
}

say "Behind the nginx of the server"
open_site
version() { ask api.test /v1/health | sed -n 's/.*"version": *"\([^"]*\)".*/\1/p'; }
until [ "$(version)" = first ]; do sleep 0.2; done
expect "http leads to https" \
  "$(as_root curl -s -o /dev/null -w '%{http_code} %{redirect_url}' --resolve api.test:80:127.0.0.1 http://api.test/v1/health)" \
  "301 https://api.test/v1/health"
panel=$(as_deployer sed -n 's/^ADMIN_PATH=//p' litline/.env)
expect "the panel is where only its owner knows" "$(status api.test "/$panel/login/") $(status api.test /admin/login/)" "200 404"
headers() { ask "$1" "$2" -o /dev/null -D - | tr -d '\r' | tr 'A-Z' 'a-z' | grep -E '^(x-|referrer-|strict-)' | sort | tr '\n' ';'; }
expect "the panel says once how safe it wants to be" "$(headers api.test "/$panel/login/")" \
  "referrer-policy: same-origin;strict-transport-security: max-age=31536000; includesubdomains;x-content-type-options: nosniff;x-frame-options: deny;"
style=$(ask api.test "/$panel/login/" | grep -o '/static/admin/css/base\.[0-9a-f]*\.css')
expect "its files come from the proxy and may be kept" \
  "$(ask api.test "$style" -o /dev/null -w '%{http_code} %header{cache-control}')" "200 public, max-age=31536000, immutable"
in_live web python manage.py shell -v 0 <<'PYTHON'
from apps.publishing.services import publish_course
from apps.publishing.tests.factories import make_course, make_course_unit, make_ready_story
course = make_course()
make_ready_story(course, make_course_unit(course))
publish_course(course)
PYTHON
expect "a published file" "$(ask content.test /v1/courses.json -o /dev/null -w '%{http_code} %header{cache-control}')" "200 public, max-age=60"
expect "and what kind of file it is" "$(headers content.test /v1/courses.json)" "x-content-type-options: nosniff;"
expect "the name of the files shows nothing else" "$(status content.test /v1/health)" 404
expect "the site says who is responsible for it" "$(ask site.test /kvkk | grep -c 'Someone Else<br>')" 1
expect "and shows nothing of the panel" "$(status site.test "/$panel/login/") $(status site.test /v1/health)" "404 404"

say "Closed doors"
open_ports=$(docker run --rm --network "$name" caddy:2-alpine sh -c \
  'for port in 22 80 443 2019 3002 5432 8000 8080 8300; do nc -z -w 1 server "$port" && printf "%s " "$port"; done; true')
expect "open to the outside" "$open_ports" "22 80 443 "
for service in postgres web worker caddy; do
  [ "$(in_live "$service" id -u)" != 0 ] || fail "$service runs as root"
done
if in_live web python -c 'import socket; socket.create_connection(("example.com", 443), 3)' 2>/dev/null; then
  fail "the web server reaches the internet"
fi
many() { # HOW MANY, NAME, PATH, curl options: the different answers, one of each
  count=$1
  host=$2
  path=$3
  shift 3
  as_root sh -c 'count=$1; shift; for i in $(seq "$count"); do curl -ks -o /dev/null -w "%{http_code}\n" "$@"; done | sort -u | tr "\n" " "' \
    - "$count" --resolve "$host:443:127.0.0.1" "$@" "https://$host$path"
}
expect "a hundred questions at once are too many" "$(many 100 api.test /v1/config)" "200 429 "
expect "a hundred files are not" "$(many 100 content.test /v1/courses.json)" "200 "
expect "nor is a tenth look at the panel" "$(many 10 api.test "/$panel/login/")" "200 "
expect "a tenth password is" "$(many 10 api.test "/$panel/login/" -X POST -d x)" "403 429 "

say "The voice, within the limits of the server"
in_live worker python manage.py shell -v 0 <<'PYTHON'
import time
from apps.audio.models import Voice
from apps.pipeline.providers.kokoro import KokoroTts
start = time.monotonic()
words = "Deniz runs to the stop and looks at the red bus".split()
spoken = KokoroTts().synthesize(" ".join(words) + ".", words, Voice.objects.filter(provider="kokoro").first())
assert len(spoken.times) == len(words), spoken.times
print(f"   ok  a sentence of {len(words)} words in {time.monotonic() - start:.0f} s, the model included")
PYTHON

say "A version that does not work"
# The page of the panel stands for the web server: looking at it has no limit, unlike the questions of the app.
as_root sh -c 'while :; do
  for site in "api.test/$1/login/" content.test/v1/courses.json; do
    answer=$(curl -ks -m 20 -o /dev/null -w "%{http_code}" --resolve "${site%%/*}:443:127.0.0.1" "https://$site")
    [ "$answer" = 200 ] || echo "$(date +%s%3N) ${site%%/*} $answer" >>/tmp/ours-failed
  done
  sleep 0.1
done' - "$panel" >/dev/null 2>&1 &
if tools/deploy.sh broken deploy 2>"$work/broken"; then fail "a broken version was taken for a good one"; fi
grep -q "Version broken does not work; first goes on." "$work/broken" || fail "$(cat "$work/broken")"
expect "the old one goes on" "$(version)" first
expect "nobody noticed" "$(as_root sh -c 'cat /tmp/ours-failed 2>/dev/null | wc -l')" 0

# A change of version replaces the proxy as well, and nobody answers meanwhile. How long that takes depends on how busy
# this computer is, so a bare container is replaced right after it: ours may not be away for much longer.
short_change() {
  ours=$(as_root sh -c 'touch /tmp/ours-failed
    awk "NR == 1 {first = \$1} {last = \$1} END {print last - first}" /tmp/ours-failed; rm /tmp/ours-failed')
  bare=$(as_root sh -euc '
    start() { docker run -d --init --name bare -p 127.0.0.1:3999:80 caddy:2-alpine caddy respond --listen :80 >/dev/null; }
    answers() { until curl -sf -m 2 -o /dev/null http://127.0.0.1:3999/; do sleep 0.05; done; }
    start; answers
    before=$(date +%s%3N)
    docker stop bare >/dev/null; docker rm bare >/dev/null; start; answers
    echo $(($(date +%s%3N) - before))
    docker rm -f bare >/dev/null')
  [ "$ours" -le $((2 * bare + 1000)) ] || fail "away for $ours ms, while a bare container is replaced in $bare ms"
  echo "   ok  away for $ours ms; a bare container is replaced in $bare ms"
}

say "The next version"
tools/deploy.sh second deploy
short_change
expect "the new one answers" "$(version)" second
expect "the database was saved before" "$(as_deployer 'ls litline/dumps | wc -l')" 2
expect "the broken version is gone" "$(as_root docker image ls -q --filter reference='*/litline/web:broken' | wc -l | tr -d ' ')" 0

say "And back"
tools/deploy.sh second rollback
expect "the first one answers again" "$(version)" first
expect "the story is still there" "$(status content.test /v1/courses.json)" 200
short_change
say "A backup, and back to it"
on_server backup
backup=$(as_deployer 'ls -d litline/backups/*')
published() { in_live web python manage.py shell -v 0 -c 'from apps.publishing.models import Release; print(Release.objects.count())'; }
expect "what is there" "$(published)" 1
in_live web python manage.py shell -v 0 -c 'from apps.publishing.models import Release; Release.objects.all().delete()'
in_live web sh -c 'rm -r /data/publish/v1'
expect "and lost" "$(published) $(status content.test /v1/courses.json)" "0 404"
if echo no | on_server "restore ${backup#litline/}"; then fail "restored without a yes"; fi
echo yes | on_server "restore ${backup#litline/}"
expect "is back" "$(published) $(status content.test /v1/courses.json)" "1 200"
expect "and what was there meanwhile is saved" "$(as_deployer 'ls litline/backups | wc -l')" 2
say "The backup of the night"
as_deployer 'for day in $(seq 10 29); do mkdir -p "litline/backups/nightly/2020-01-$day-041500"; done'
expect "nobody says there was one" "$(status api.test /status/backup)" 404
on_server nightly
expect "and now everybody can see when" "$(ask api.test /status/backup | cut -c1-10)" "$(date -u +%Y-%m-%d)"
expect "fourteen stay" "$(as_deployer 'ls litline/backups/nightly | wc -l')" 14
expect "the oldest are gone" "$(as_deployer 'ls litline/backups/nightly | head -1')" 2020-01-17-041500
expect "those made by hand stay" "$(as_deployer 'ls -d litline/backups/2* | wc -l')" 2
for day in $(seq 1 31); do mkdir -p "$work/copies/2020-01-$(printf %02d "$day")-041500"; done
copy=$(tools/fetch_backup.sh "$work/copies")
expect "a copy leaves the server" "$(LC_ALL=C ls "$copy" | tr '\n' ' ')" "SHA256SUMS code-version.txt database.dump documents.tar.gz files.tar.gz "
expect "thirty copies stay" "$(ls "$work/copies" | wc -l | tr -d ' ') $(ls "$work/copies" | head -1)" "30 2020-01-03-041500"
expect "and is fetched once" "$(tools/fetch_backup.sh "$work/copies")" "$copy"
as_deployer 'XDG_RUNTIME_DIR=/tmp systemd-analyze --user verify litline/releases/first/litline-backup.service litline/releases/first/litline-backup.timer'

snapshot after
compare before after || fail "somebody else was touched"

say "Removed without a trace"
on_server remove
as_root sh -c 'rm /etc/nginx/sites-enabled/litline.example /etc/nginx/sites-available/litline.example && nginx -t -q && nginx -s reload'
snapshot removed
compare before removed || fail "somebody else was touched"
grep -q "litline-\|:8300\|\.test" "$work/removed" && fail "something is left" || true
expect "the neighbour was asked" "$(as_root sh -c '[ "$(wc -l </tmp/neighbour-asked)" -gt 100 ] && echo often')" often
expect "and always answered" "$(as_root sh -c 'cat /tmp/neighbour-failed 2>/dev/null | wc -l')" 0

say "The stories are still there, also after the machine was off"
tools/deploy.sh first deploy
open_site
docker restart "$name-server" >/dev/null
tries=0
until [ "$(version)" = first ] && [ "$(status content.test /v1/courses.json)" = 200 ]; do
  tries=$((tries + 1))
  [ "$tries" -lt 60 ] || fail "not back after a restart"
  sleep 1
done
expect "everybody is back" "$(ask neighbour.example /)" neighbour
say "Everything went as it should."
