#!/usr/bin/env bash
# Deploy the images built as $TAG on this machine with Docker Compose.
# Secrets are created on the first run and kept outside the repository.
set -euo pipefail
cd "$(dirname "$0")/.."
secrets=${DEPLOY_ENV_FILE:-$HOME/hackfusion.env}
if [ ! -f "$secrets" ]; then
  (umask 077; {
    echo "DB_PASSWORD=$(openssl rand -hex 16)"
    echo "SECRET_KEY=$(openssl rand -hex 32)"
    echo "ADMIN_PASSWORD=$(openssl rand -hex 12)"
  } > "$secrets")
fi
docker compose --env-file "$secrets" up --detach --no-build --wait
docker compose --env-file "$secrets" ps
