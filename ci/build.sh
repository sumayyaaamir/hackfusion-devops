#!/usr/bin/env bash
# Build the three images. REGISTRY and TAG decide their names.
set -euo pipefail
cd "$(dirname "$0")/.."
export DB_PASSWORD=unused SECRET_KEY=unused ADMIN_PASSWORD=unused
docker compose build
docker images --filter "reference=${REGISTRY:-hackfusion}/*:${TAG:-local}"
