#!/usr/bin/env bash
# Backend unit tests against a real PostgreSQL. Needs Docker only.
# Writes coverage.xml (for SonarQube) and test-results/unit.xml.
set -euo pipefail
cd "$(dirname "$0")/.."
name="hackfusion-unit-$$"
trap 'docker rm -f "$name-db" >/dev/null 2>&1 || true; docker network rm "$name" >/dev/null 2>&1 || true' EXIT

mkdir -p test-results
docker network create "$name" >/dev/null
docker run -d --name "$name-db" --network "$name" \
  -e POSTGRES_USER=hackfusion -e POSTGRES_DB=hackfusion -e POSTGRES_PASSWORD=hackfusion \
  postgres:17-alpine >/dev/null
for _ in $(seq 30); do
  docker exec "$name-db" pg_isready -q -h 127.0.0.1 -U hackfusion && break
  sleep 1
done

docker run --rm --network "$name" -v "$PWD:/repo" -w /repo \
  -e DB_HOST="$name-db" -e DB_PASSWORD=hackfusion -e PYTHONDONTWRITEBYTECODE=1 -e OWNER="$(id -u):$(id -g)" \
  python:3.13-slim sh -c '
    pip install --quiet --root-user-action=ignore --disable-pip-version-check -r backend/requirements-dev.txt
    status=0
    python -m pytest backend/tests -v -p no:cacheprovider --junitxml=test-results/unit.xml \
      --cov=backend --cov-config=ci/coveragerc --cov-report=term --cov-report=xml \
      --cov-fail-under=80 || status=$?
    chown -R "$OWNER" coverage.xml test-results
    exit $status'
