# Local runtime

## Component status

`components.lock` pins the master contracts and the four sibling repositories.
The current component revisions do not ship Dockerfiles or production runtime
images. Compose therefore uses clearly labelled Alpine/Nginx placeholders for
backend, worker and CLI, and serves the Nginx placeholder page for the GUI.
These services prove wiring, mounts and dependency gates only; they do not
retrieve portal data or provide the application API.

Build images from the pinned component repositories before treating the stack
as an application runtime. Do not replace the placeholders with credentials,
portal sessions or receipt fixtures.

## Data boundaries

PostgreSQL and Redis persist only under the explicit paths in `.env`. The
worker alone receives writable mounts for `archive/` and `encrypted-backup/`.
Neither database has a host port. The GUI is bound to `127.0.0.1` only. Vault
material is intentionally not mounted by this placeholder stack.

The archive and encrypted-backup directories are sensitive local data. Keep
them outside version control and use filesystem encryption or an encrypted
backup target before storing real receipts.
