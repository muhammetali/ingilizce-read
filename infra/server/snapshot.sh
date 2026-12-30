#!/bin/sh
# Prints what is on a server, one fact per line, without changing anything: ssh SERVER sh -s <infra/server/snapshot.sh
# tools/compare_snapshots.py says what is different between two of these. What needs rights that the user does not have
# is left out and named, so that nobody takes it for "there is nothing".
set -u
export LC_ALL=C
fact() { sed "s|^|$1	|"; }
missing() { echo "$1" | fact unseen; }

{
  uname -srm
  (. /etc/os-release && echo "$PRETTY_NAME")
} 2>/dev/null | fact system
{
  echo "processors $(nproc)"
  free -m 2>/dev/null | awk '/^Mem/ {print "memory " $2 " MB, free " $7 " MB"}'
  df -Pm / /var/lib/docker "$HOME" 2>/dev/null | awk 'NR > 1 {print "disk " $6 ": " $2 " MB, free " $4 " MB"}' | sort -u
  echo "load $(cut -d' ' -f1-3 /proc/loadavg)"
} | fact now

if command -v systemctl >/dev/null && systemctl list-units >/dev/null 2>&1; then
  systemctl list-units --type=service --state=running --plain --no-legend | awk '{print $1}' | while read -r unit; do
    echo "$unit since $(systemctl show -p ActiveEnterTimestamp --value "$unit")"
  done | fact service
else
  missing "services: no systemd"
fi

# TCP and UDP: who listens where. Without root the name of the program stays unknown.
if command -v ss >/dev/null; then
  ss -tulnH | awk '{print $1, $5}' | sort -u | fact port
else
  netstat -tuln | awk '/^(tcp|udp)/ {print $1, $4}' | sort -u | fact port
fi

if docker info >/dev/null 2>&1; then
  docker version -f 'docker {{.Server.Version}}' | fact system
  docker compose version --short 2>/dev/null | sed 's/^/compose /' | fact system
  docker ps -aq | xargs -r docker inspect \
    -f '{{.Name}} {{.Config.Image}} {{.State.Status}} since {{.State.StartedAt}} restarts {{.RestartCount}}' | fact container
  docker network ls --format '{{.Name}} {{.Driver}}' | fact network
  docker volume ls --format '{{.Name}}' | fact volume
  docker image ls --format '{{.Repository}}:{{.Tag}} {{.ID}}' | fact image
else
  missing "containers: no docker for this user"
fi

if [ -d /etc/nginx ]; then
  find /etc/nginx -type f 2>/dev/null | while read -r file; do
    if [ -r "$file" ]; then sha256sum "$file" | awk '{print $2, $1}' | fact nginx; else missing "$file"; fi
  done
  find /etc/nginx -type l -exec sh -c 'echo "$1 -> $(readlink "$1")"' - {} \; 2>/dev/null | fact nginx
  # The sites of everybody, asked from inside.
  grep -rhsE '^[[:space:]]*server_name[[:space:]]' /etc/nginx/ | sed 's/#.*//; s/;//g; s/^[[:space:]]*server_name//' |
    tr -s ' \t' '\n\n' | grep -E '^[A-Za-z0-9.-]+\.[A-Za-z0-9-]+$' | sort -u | while read -r name; do
    for scheme in http https; do
      port=80
      [ "$scheme" = http ] || port=443
      code=$(curl -ks -m 10 -o /dev/null -w '%{http_code}' --resolve "$name:$port:127.0.0.1" "$scheme://$name/") || true
      echo "$scheme://$name $code"
    done
  done | fact site
else
  missing "nginx: no /etc/nginx"
fi

crontab -l 2>/dev/null | sha256sum | awk '{print "crontab", $1}' | fact timer
