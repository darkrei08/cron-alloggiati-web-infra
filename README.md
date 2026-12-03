# Alloggiati Archive infrastructure

Docker Compose and local orchestration for the independent backend, worker, frontend and CLI repositories.

This repository pins component versions, provides health checks and explicit archive/backup mounts, and contains no production deployment claim. Native installers and Flatpak remain outside the MVP.

## Quick start

```sh
cp .env.example .env
./scripts/validate-compose.sh
./scripts/smoke.sh

docker compose up -d
```

The GUI placeholder is available at <http://127.0.0.1:5173>. PostgreSQL and
Redis have no host ports. Stop the local stack with `docker compose down`;
state remains only in the paths configured in `.env`.

The component repositories currently have no Dockerfiles or runtime images.
The backend, worker and CLI services therefore run explicit pinned-revision
placeholders, while Nginx serves a frontend placeholder page. This Compose
file validates local wiring and dependency health gates; it is not a complete
application runtime until images are built from the revisions in
`components.lock`. See [`docs/runtime.md`](docs/runtime.md).

Validation scripts do not start containers and do not require portal access.
