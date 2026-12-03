#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
if docker compose version >/dev/null 2>&1; then
  compose='docker compose'
elif command -v docker-compose >/dev/null 2>&1; then
  compose='docker-compose'
else
  echo 'BLOCKED: Docker Compose is not installed' >&2
  exit 2
fi

config=$($compose config)
for service in postgres redis backend worker frontend cli; do
  printf '%s\n' "$config" | grep -Eq "^  ${service}:$" || {
    echo "FAIL: missing service ${service}" >&2
    exit 1
  }
done
printf '%s\n' "$config" | grep -q 'condition: service_healthy' || {
  echo 'FAIL: dependency health gates are missing' >&2
  exit 1
}
printf '%s\n' "$config" | grep -q '/var/lib/alloggiati/archive' || {
  echo 'FAIL: archive mount is missing' >&2
  exit 1
}
printf '%s\n' "$config" | grep -q '/var/lib/alloggiati/encrypted-backup' || {
  echo 'FAIL: encrypted-backup mount is missing' >&2
  exit 1
}
if printf '%s\n' "$config" | grep -Eq '[[:space:]]-?[[:space:]]*[^ ]*:5432:|[[:space:]]-?[[:space:]]*[^ ]*:6379:'; then
  echo 'FAIL: database or Redis host port is exposed' >&2
  exit 1
fi

echo 'PASS: local Compose smoke checks passed (no containers started)'
