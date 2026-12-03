#!/bin/sh
set -eu

cd "$(dirname "$0")/.."

if [ -f .env ]; then
  set -a
  . ./.env
  set +a
fi

: "${REGISTRY:?REGISTRY is required, for example 192.168.87.11:8080}"
: "${REGISTRY_OWNER:?REGISTRY_OWNER is required, for example darkrei08}"

if docker compose version >/dev/null 2>&1; then
  compose='docker compose'
elif command -v docker-compose >/dev/null 2>&1; then
  compose='docker-compose'
else
  echo 'BLOCKED: Docker Compose is not installed' >&2
  exit 2
fi

# One image per source repository, named after that repository.
component_dir() {
  case "$1" in
    backend) printf '%s' "${BACKEND_PATH:-../backend}" ;;
    worker) printf '%s' "${WORKER_PATH:-../worker}" ;;
    frontend) printf '%s' "${FRONTEND_PATH:-../frontend}" ;;
    cli) printf '%s' "${CLI_PATH:-../cli}" ;;
  esac
}

images=''
for component in backend worker frontend cli; do
  dir=$(component_dir "$component")
  if [ -n "$(git -C "$dir" status --porcelain 2>/dev/null)" ]; then
    echo "BLOCKED: $dir has uncommitted changes; a stable revision is required" >&2
    exit 1
  fi
  revision=$(git -C "$dir" rev-parse --short HEAD)
  image="$REGISTRY/$REGISTRY_OWNER/cron-alloggiati-web-$component:$revision"
  images="$images $component=$image"
done

for entry in $images; do
  component=${entry%%=*}
  image=${entry#*=}
  echo "==> building $component as $image"
  case "$component" in
    backend) BACKEND_IMAGE=$image $compose build backend ;;
    worker) WORKER_IMAGE=$image $compose build worker ;;
    frontend) FRONTEND_IMAGE=$image $compose build frontend ;;
    cli) CLI_IMAGE=$image $compose build cli ;;
  esac
  docker push "$image"
done

status=0
for entry in $images; do
  image=${entry#*=}
  if ! digest=$(docker buildx imagetools inspect "$image" --format '{{json .Manifest.Digest}}' 2>/dev/null); then
    echo "FAIL: $image is not readable from $REGISTRY" >&2
    status=1
    continue
  fi
  printf '%s %s\n' "$image" "$digest"
done

if [ "$status" -ne 0 ]; then
  exit 1
fi

echo 'PASS: published images match their source repositories'
