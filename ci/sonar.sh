#!/usr/bin/env bash
# Analyse the code with SonarQube and fail when the quality gate fails.
# Set SONAR_HOST_URL and SONAR_TOKEN to use an existing server. Without them a
# temporary server is started, which is what the GitHub pipeline does.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p test-results
network=${SONAR_NETWORK:-hackfusion-sonar}
docker network inspect "$network" >/dev/null 2>&1 || docker network create "$network" >/dev/null

if [ -z "${SONAR_HOST_URL:-}" ]; then
  SONAR_HOST_URL=http://sonarqube:9000
  password="Aa1!$(openssl rand -hex 12)"
  docker rm -f sonarqube >/dev/null 2>&1 || true
  docker run -d --name sonarqube --network "$network" -p 127.0.0.1:9000:9000 \
    -e SONAR_ES_BOOTSTRAP_CHECKS_DISABLE=true sonarqube:community >/dev/null

  # Call the server's API from inside its network.
  call() { docker run --rm --network "$network" curlimages/curl:8.15.0 -sS --fail-with-body "$@"; }

  echo "Waiting for SonarQube to start"
  for _ in $(seq 60); do
    call "$SONAR_HOST_URL/api/system/status" 2>/dev/null | grep -q '"UP"' && break
    sleep 5
  done
  call -u admin:admin -X POST "$SONAR_HOST_URL/api/users/change_password" \
    --data-urlencode login=admin --data-urlencode previousPassword=admin --data-urlencode "password=$password"
  SONAR_TOKEN=$(call -u "admin:$password" -X POST "$SONAR_HOST_URL/api/user_tokens/generate" -d name=pipeline \
    | python3 -c 'import json, sys; print(json.load(sys.stdin)["token"])')
  call -u "admin:$password" -X POST "$SONAR_HOST_URL/api/projects/create" -d project=hackfusion -d name=HackFusion >/dev/null

  # Our own gate checks the whole code base, not only new lines.
  call -u "admin:$password" -X POST "$SONAR_HOST_URL/api/qualitygates/create" -d name=HackFusion >/dev/null
  while read -r metric operator limit; do
    call -u "admin:$password" -X POST "$SONAR_HOST_URL/api/qualitygates/create_condition" \
      -d gateName=HackFusion -d "metric=$metric" -d "op=$operator" -d "error=$limit" >/dev/null
    echo "Gate: fail when $metric is $operator $limit"
  done <<'GATE'
security_rating GT 1
reliability_rating GT 1
coverage LT 80
duplicated_lines_density GT 5
GATE
  call -u "admin:$password" -X POST "$SONAR_HOST_URL/api/qualitygates/select" \
    -d gateName=HackFusion -d projectKey=hackfusion
  # For the screenshot step. The server is thrown away with the runner.
  (umask 077; printf '%s' "$password" > "${SONAR_PASSWORD_FILE:-/tmp/sonar-password}")
fi

docker run --rm --network "$network" -v "$PWD:/usr/src" --user "$(id -u):$(id -g)" \
  -e SONAR_HOST_URL="$SONAR_HOST_URL" -e SONAR_TOKEN="$SONAR_TOKEN" -e SONAR_USER_HOME=/tmp/sonar-home \
  sonarsource/sonar-scanner-cli:12 -Dsonar.qualitygate.wait=true -Dsonar.working.directory=/tmp/sonar-work \
  | tee test-results/sonar.txt
