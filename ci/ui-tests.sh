#!/usr/bin/env bash
# Start the three tiers from the built images and run the browser tests.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p test-results/screens
export COMPOSE_PROJECT_NAME=hackfusion-test FRONTEND_PORT=${TEST_PORT:-18080} METRICS_BIND=127.0.0.1
DB_PASSWORD=$(openssl rand -hex 16) SECRET_KEY=$(openssl rand -hex 32) ADMIN_PASSWORD=$(openssl rand -hex 12)
export DB_PASSWORD SECRET_KEY ADMIN_PASSWORD
trap 'docker compose down --volumes --timeout 5' EXIT

docker build --quiet --tag hackfusion/ui-tests tests/ui
docker compose up --detach --no-build --wait
docker compose ps | tee test-results/containers.txt

docker run --rm --network hackfusion-test_web --shm-size=1g \
  -v "$PWD/test-results:/results" -e SCREENSHOT_DIR=/results/screens -e SE_AVOID_STATS=true \
  -e BASE_URL=http://frontend:8080 -e ADMIN_PASSWORD hackfusion/ui-tests | tee test-results/ui.txt
