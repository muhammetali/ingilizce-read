#!/bin/sh
# Runs inside the Caddy image (`make caddy-test`): asks for the pages of the site, and checks how long each kind of file
# may be kept.
set -eu
mkdir -p /srv/publish/v1/courses/en-tr/catalog /srv/publish/v1/stories /srv/static/admin /srv/status
echo '{}' | tee /srv/publish/v1/courses.json /srv/publish/v1/courses/en-tr/current.json \
  /srv/publish/v1/courses/en-tr/catalog/000001-0123456789abcdef.json /srv/publish/v1/stories/audio-1.m4a \
  /srv/publish/v1/stories/base-1.json /srv/static/admin/base.css /srv/static/admin/base.0123456789ab.css >/dev/null
date >/srv/status/backup
# Stands for the web server.
echo '127.0.0.1 web' >>/etc/hosts
caddy respond --listen :8000 >/dev/null 2>&1 &

proxy=
# start NAME=VALUE...
start() {
  [ -z "$proxy" ] || { kill "$proxy" && wait "$proxy" || true; }
  env "$@" caddy run --config /etc/caddy/Caddyfile >/tmp/caddy.log 2>&1 &
  proxy=$!
  tries=0
  until wget -q -O /dev/null http://localhost:8080/content/v1/courses.json 2>/dev/null; do
    tries=$((tries + 1))
    [ "$tries" -lt 50 ] || { cat /tmp/caddy.log; exit 1; }
    sleep 0.1
  done
}

failed=0
wrong() {
  echo "WRONG $1"
  failed=1
}
host=localhost
expect() { # PATH STATUS CACHE-CONTROL
  # Not wget: it hides the headers of an answer that is an error.
  # Whoever hangs up at once is not answered by the server behind, hence the sleep.
  answer=$({ printf 'GET /%s HTTP/1.0\r\nHost: %s\r\n\r\n' "$1" "$host"; sleep 0.2; } | nc localhost 8080 | tr -d '\r')
  status=$(echo "$answer" | sed -n '1s/^HTTP\/1.[01] \([0-9]*\).*/\1/p')
  cache=$(echo "$answer" | sed -n 's/^[Cc]ache-[Cc]ontrol: //p')
  if [ "$status" = "$2" ] && [ "$cache" = "$3" ]; then
    echo "ok    $host/$1"
  else
    wrong "$host/$1: got $status '$cache', expected $2 '$3'"
  fi
}
says() { # WORDS: the last answer has them
  echo "$answer" | grep -qF -- "$1" || wrong "it does not say: $1"
}

start SITE_HOST=site.test SITE_OWNER="Someone Else" SITE_CONTACT=someone@site.test ADS_PUBLISHER=pub-1
# The only place that says how long a published file may be kept: the publication itself sends no such rule.
expect content/v1/stories/base-1.json 200 "public, max-age=31536000, immutable"
expect content/v1/stories/audio-1.m4a 200 "public, max-age=31536000, immutable"
# The kind of content comes from the name as well; the publication names it for a storage that would keep it.
says "Content-Type: audio/mp4"
expect content/v1/courses/en-tr/catalog/000001-0123456789abcdef.json 200 "public, max-age=31536000, immutable"
expect content/v1/courses.json 200 "public, max-age=60"
expect content/v1/courses/en-tr/current.json 200 "public, max-age=60"
expect content/v1/stories/base-2.json 404 "no-store"
expect content/v1/courses/other/current.json 404 "no-store"
# Asked to see whether it is new.
expect status/backup 200 "no-store"
expect status/other 404 "no-store"
# The files of the panel: the name of the first one changes with what is in it.
expect static/admin/base.0123456789ab.css 200 "public, max-age=31536000, immutable"
expect static/admin/base.css 200 "public, max-age=60"
# Everything else is a question for the web server.
expect static/admin/none.css 200 ""
expect v1/health 200 ""
expect gizlilik 200 ""

host=site.test
for page in "" gizlilik privacy kvkk kosullar; do
  # The proxy in front would hide the address in the texts behind a script, which the policy keeps from running.
  expect "$page" 200 "public, max-age=300, no-transform"
  says "</footer>"
  says "mailto:someone@site.test"
  says "<link rel=\"canonical\" href=\"https://site.test/$page\">"
  says "Content-Security-Policy: default-src 'none'"
  [ -z "$page" ] || says "Someone Else"
  if echo "$answer" | grep -q '{{\|<no value>'; then wrong "/$page is not filled in"; fi
done
expect app-ads.txt 200 "public, max-age=300, no-transform"
says "google.com, pub-1, DIRECT, f08c47fec0942fa0"
expect style.css 200 "public, max-age=300, no-transform"
expect brand/literata.woff2 200 "public, max-age=86400"
expect none 404 "no-store, no-transform"
says "Bu adreste bir sayfa yok"
# What the pages are made of is no page, and nothing of the rest of Litline is here.
expect parts/footer.html 404 "no-store, no-transform"
expect content/v1/courses.json 404 "no-store, no-transform"
expect status/backup 404 "no-store, no-transform"
expect v1/health 404 "no-store, no-transform"

# Before we have an account at the ad network.
start SITE_HOST=site.test
expect app-ads.txt 404 "no-store, no-transform"
exit $failed
