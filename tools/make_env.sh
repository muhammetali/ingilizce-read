#!/bin/sh
# Usage: tools/make_env.sh [FOLDER]
# Creates FOLDER/.env from FOLDER/.env.example with a random value for every "change-me".
# An existing .env is never changed: the names it lacks are listed instead.
set -eu
folder=${1:-$(cd "$(dirname "$0")/.." && pwd)}
example=$folder/.env.example
target=$folder/.env
names() { sed -n 's/^\([A-Z][A-Z0-9_]*\)=.*/\1/p' "$1"; }

if [ -e "$target" ]; then
  missing=$(names "$example" | while read -r name; do
    names "$target" | grep -qx "$name" || echo "  $name"
  done)
  [ -z "$missing" ] && exit 0
  echo ".env lacks these variables; copy their lines from .env.example and fill them in:" >&2
  echo "$missing" >&2
  exit 1
fi

umask 077
draft=$(mktemp "$folder/.env.XXXXXX")
trap 'rm -f "$draft"' EXIT
while IFS= read -r line || [ -n "$line" ]; do
  case $line in
    *=change-me) printf '%s=%s\n' "${line%%=*}" "$(openssl rand -hex 32)" ;;
    *) printf '%s\n' "$line" ;;
  esac
done <"$example" >"$draft"
mv "$draft" "$target"
echo "Created .env with random local values."
