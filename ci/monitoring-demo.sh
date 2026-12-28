#!/usr/bin/env bash
# Start the app and the separate monitoring stack, create traffic, then stop
# the backend to prove that the AppDown alert fires.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p test-results/pictures
export METRICS_BIND=172.17.0.1
DB_PASSWORD=$(openssl rand -hex 16) SECRET_KEY=$(openssl rand -hex 32) ADMIN_PASSWORD=$(openssl rand -hex 12) GRAFANA_PASSWORD=$(openssl rand -hex 12)
export DB_PASSWORD SECRET_KEY ADMIN_PASSWORD GRAFANA_PASSWORD

docker compose up --detach --build --wait
docker compose --file monitoring/exporters.yml up --detach
docker compose --file monitoring/docker-compose.yml up --detach
timeout 120 sh -c 'until curl -fs http://localhost:3000/api/health && curl -fs http://localhost:9090/-/ready; do sleep 2; done'

echo "Creating four minutes of traffic"
number=0
end=$((SECONDS + 240))
while [ $SECONDS -lt $end ]; do
  number=$((number + 1))
  curl -s -o /dev/null http://localhost:8080/api/stats
  curl -s -o /dev/null http://localhost:8080/api/status
  curl -s -o /dev/null http://localhost:8080/api/teams
  if [ $((number % 100)) -eq 1 ] && [ $number -lt 1500 ]; then
    curl -s -o /dev/null -H 'Content-Type: application/json' http://localhost:8080/api/teams \
      -d "{\"name\": \"Load test $number\", \"lead_email\": \"load@example.edu\", \"track\": \"Cloud & DevOps\", \"members\": 4}"
  fi
  sleep 0.1
done

query() { curl -fsG http://localhost:9090/api/v1/query --data-urlencode "query=$1"; }
{
  echo '$ docker ps'
  docker ps --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}'
  echo
  echo '# Prometheus targets (1 = up)'
  query 'up' | python3 -c 'import json, sys; [print(f"{r["metric"]["job"]:<12} {r["metric"]["instance"]:<30} {r["value"][1]}") for r in json.load(sys.stdin)["data"]["result"]]'
} | tee test-results/monitoring.txt
ci/capture.sh page 'http://localhost:3000/d/hackfusion?kiosk&from=now-5m&to=now' test-results/pictures/grafana-dashboard.png 10
ci/capture.sh page 'http://localhost:9090/targets' test-results/pictures/prometheus-targets.png

echo "Stopping the backend"
docker compose stop backend
for _ in $(seq 40); do
  query 'ALERTS{alertname="AppDown", alertstate="firing"}' | grep -q AppDown && fired=yes && break
  sleep 5
done
ci/capture.sh page 'http://localhost:9090/alerts' test-results/pictures/prometheus-alert.png
ci/capture.sh page 'http://localhost:3000/d/hackfusion?kiosk&from=now-5m&to=now' test-results/pictures/grafana-app-down.png 10
[ "${fired:-no}" = yes ] && echo "The AppDown alert fired" | tee -a test-results/monitoring.txt

docker compose start backend
for _ in $(seq 40); do
  query 'ALERTS{alertname="AppDown"}' | grep -q AppDown || { echo "The alert cleared after the backend came back" | tee -a test-results/monitoring.txt; exit 0; }
  sleep 5
done
exit 1
