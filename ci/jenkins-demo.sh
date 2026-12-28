#!/usr/bin/env bash
# Start Jenkins, run the pipeline once and photograph the result.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p test-results/pictures
JENKINS_ADMIN_PASSWORD=$(openssl rand -hex 12)
export JENKINS_ADMIN_PASSWORD
sudo mkdir -p /var/jenkins_home
docker compose --file jenkins/docker-compose.yml up --detach --build
url=http://localhost:8090
api() { curl -fsS -u "admin:$JENKINS_ADMIN_PASSWORD" "$@"; }
timeout 300 sh -c "until curl -fs -o /dev/null $url/login; do sleep 3; done"
timeout 120 bash -c "until curl -fs -o /dev/null -u admin:$JENKINS_ADMIN_PASSWORD $url/job/hackfusion/api/json; do sleep 3; done"

jar=$(mktemp)
crumb=$(api -c "$jar" "$url/crumbIssuer/api/json" | python3 -c 'import json, sys; print(json.load(sys.stdin)["crumb"])')
api -b "$jar" -H "Jenkins-Crumb: $crumb" -X POST "$url/job/hackfusion/build"

result=null
for _ in $(seq 240); do
  result=$(api "$url/job/hackfusion/1/api/json" 2>/dev/null | python3 -c 'import json, sys; print(json.load(sys.stdin)["result"])' 2>/dev/null || echo null)
  case $result in null | None) sleep 10 ;; *) break ;; esac
done
api "$url/job/hackfusion/1/consoleText" > test-results/jenkins-console.txt || true
tail -n 60 test-results/jenkins-console.txt
JENKINS_PASSWORD=$JENKINS_ADMIN_PASSWORD ci/capture.sh jenkins "$url" test-results/pictures || true
echo "Jenkins build result: $result"
[ "$result" = SUCCESS ]
