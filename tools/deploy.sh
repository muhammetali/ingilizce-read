#!/bin/sh
# Usage: SERVER=<name in ~/.ssh/config> tools/deploy.sh VERSION COMMAND
# Brings the release files of this folder to the server as those of VERSION and runs a command of release.sh there:
# prepare, deploy, rollback, backup, schedule, nightly, status, site or remove. `make deploy-prod` looks first whether VERSION may go out.
set -eu
cd "$(dirname "$0")/.."
version=$1
command=$2
remote() { ${SSH:-ssh} "${SERVER:?the name of the server in ~/.ssh/config}" "$@"; }

draft=$(mktemp -d)
trap 'rm -rf "$draft"' EXIT
cp docker-compose.prod.yml infra/server/release.sh infra/server/nginx.conf infra/server/.env.example \
  infra/server/litline-backup.service infra/server/litline-backup.timer \
  tools/make_env.sh tools/backup.sh tools/restore.sh "$draft/"
tar -C "$draft" -czf - . | remote "umask 077 && mkdir -p litline/releases/$version && tar -C litline/releases/$version -xzf -"
remote "litline/releases/$version/release.sh $command"
