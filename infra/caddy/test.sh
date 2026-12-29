#!/bin/sh
# Runs inside the Caddy image (`make caddy-test`): checks how long each kind of published file may be kept.
set -eu
mkdir -p /srv/publish/v1/courses/en-tr /srv/publish/v1/stories
echo '{}' | tee /srv/publish/v1/courses.json /srv/publish/v1/courses/en-tr/current.json \
  /srv/publish/v1/stories/base-1.json >/dev/null
caddy run --config /etc/caddy/Caddyfile >/tmp/caddy.log 2>&1 &
tries=0
until wget -q -O /dev/null http://localhost:8080/content/v1/courses.json 2>/dev/null; do
  tries=$((tries + 1))
  [ "$tries" -lt 50 ] || { cat /tmp/caddy.log; exit 1; }
  sleep 0.1
done

failed=0
expect() { # PATH STATUS CACHE-CONTROL
  # Not wget: it hides the headers of an answer that is an error.
  answer=$(printf 'GET /content/%s HTTP/1.0\r\nHost: localhost\r\n\r\n' "$1" | nc localhost 8080 | tr -d '\r')
  status=$(echo "$answer" | sed -n '1s/^HTTP\/1.[01] \([0-9]*\).*/\1/p')
  cache=$(echo "$answer" | sed -n 's/^[Cc]ache-[Cc]ontrol: //p')
  if [ "$status" = "$2" ] && [ "$cache" = "$3" ]; then
    echo "ok    $1"
  else
    echo "WRONG $1: got $status '$cache', expected $2 '$3'"
    failed=1
  fi
}
expect v1/stories/base-1.json 200 "public, max-age=31536000, immutable"
expect v1/courses.json 200 "public, max-age=60"
expect v1/courses/en-tr/current.json 200 "public, max-age=60"
expect v1/stories/base-2.json 404 "no-store"
expect v1/courses/other/current.json 404 "no-store"
exit $failed
