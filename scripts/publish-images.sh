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

# Docker pushes to a host that is also a registry mirror arrive unauthenticated,
# so images are copied with skopeo instead of `docker push`.
skopeo_image=${SKOPEO_IMAGE:-quay.io/skopeo/stable:latest}
authfile=${DOCKER_AUTHFILE:-$HOME/.docker/config.json}
tls_verify=${DEST_TLS_VERIFY:-false}

[ -f "$authfile" ] || {
  echo "BLOCKED: $authfile is missing; run docker login $REGISTRY first" >&2
  exit 1
}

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
  docker run --rm --network host -v /var/run/docker.sock:/var/run/docker.sock -v "$authfile:/auth/config.json:ro" "$skopeo_image" \
    copy "docker-daemon:$image" --dest-authfile /auth/config.json --dest-tls-verify="$tls_verify" "docker://$image" \
    >/dev/null
done

status=0
for entry in $images; do
  image=${entry#*=}
  digest=$(docker run --rm --network host -v "$authfile:/auth/config.json:ro" "$skopeo_image" \
    inspect --raw --authfile /auth/config.json --tls-verify="$tls_verify" "docker://$image" 2>/dev/null \
    | sha256sum | cut -d' ' -f1) || digest=''
  if [ -z "$digest" ]; then
    echo "FAIL: $image is not readable from $REGISTRY" >&2
    status=1
    continue
  fi
  printf '%s sha256:%s\n' "$image" "$digest"
done

if [ "$status" -ne 0 ]; then
  exit 1
fi

echo 'PASS: published images match their source repositories'
