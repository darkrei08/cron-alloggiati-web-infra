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

$compose config --quiet
echo 'PASS: Compose configuration is valid'
