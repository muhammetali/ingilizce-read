#!/bin/sh
# Usage: SERVER=<name in ~/.ssh/config> tools/fetch_backup.sh FOLDER
# Brings the newest nightly backup of the live server into FOLDER, so that it outlives the server.
# The copy appears only when it has been checked; one that is here already is not fetched again. The newest thirty stay.
set -eu
umask 077 # the database knows the users of the panel
remote() { ${SSH:-ssh} "${SERVER:?the name of the server in ~/.ssh/config}" "$@"; }
mkdir -p "$1"
cd "$1"
name=$(remote 'ls litline/backups/nightly' | sort | tail -1)
[ -n "$name" ] || { echo "The server has no nightly backup yet." >&2; exit 1; }
if [ ! -e "$name" ]; then
  draft=.$name
  trap 'rm -rf "$draft"' EXIT
  rm -rf "$draft"
  mkdir "$draft"
  remote "tar -C litline/backups/nightly/$name -cf - ." | tar -C "$draft" -xf -
  (cd "$draft" && sha256sum --check --quiet SHA256SUMS)
  mv "$draft" "$name"
  # The names begin with the time.
  find . -mindepth 1 -maxdepth 1 -name '2*' | sort -r | tail -n +31 | while read -r old; do rm -r "$old"; done
fi
echo "$PWD/$name"
