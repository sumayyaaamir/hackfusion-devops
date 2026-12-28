#!/usr/bin/env bash
# Prove scaling, self-healing and persistence on the current cluster.
# Everything printed is saved in test-results/k8s-*.txt.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p test-results
ns=(-n hackfusion)
run() { echo "\$ $*"; "$@"; echo; }

{
  run kubectl get nodes
  run kubectl "${ns[@]}" get deployments,services,hpa
  run kubectl "${ns[@]}" get pods -o wide
  run kubectl "${ns[@]}" get configmaps,secrets,pvc
} | tee test-results/k8s-1-overview.txt

{
  run kubectl "${ns[@]}" scale deployment/backend --replicas=4
  run kubectl "${ns[@]}" rollout status deployment/backend --timeout=120s
  run kubectl "${ns[@]}" get pods -l app=backend
} | tee test-results/k8s-2-scaling.txt

{
  pod=$(kubectl "${ns[@]}" get pods -l app=backend -o jsonpath='{.items[0].metadata.name}')
  echo "# Crash the process inside one pod"
  run kubectl "${ns[@]}" exec "$pod" -- python -c 'import os, signal; os.kill(1, signal.SIGTERM)'
  for _ in $(seq 60); do
    restarts=$(kubectl "${ns[@]}" get pod "$pod" -o jsonpath='{.status.containerStatuses[0].restartCount}')
    [ "$restarts" -ge 1 ] && break
    sleep 1
  done
  [ "$restarts" -ge 1 ]
  kubectl "${ns[@]}" wait --for=condition=Ready "pod/$pod" --timeout=60s >/dev/null
  echo "# Kubernetes restarted it (see RESTARTS)"
  run kubectl "${ns[@]}" get pods -l app=backend
  victim=$(kubectl "${ns[@]}" get pods -l app=backend -o jsonpath='{.items[1].metadata.name}')
  echo "# Delete another pod completely"
  run kubectl "${ns[@]}" delete pod "$victim" --wait=true
  run kubectl "${ns[@]}" rollout status deployment/backend --timeout=120s
  echo "# A new pod took its place (see AGE)"
  run kubectl "${ns[@]}" get pods -l app=backend
} | tee test-results/k8s-3-self-healing.txt

{
  sql() { kubectl "${ns[@]}" exec deployment/database -- psql -U hackfusion -d hackfusion -c "$1"; }
  echo "# Save a row, delete the database pod, read the row again"
  sql "INSERT INTO teams (name, lead_email, track, members) VALUES ('Persistent Volume', 'volume@example.edu', 'Cloud & DevOps', 3)"
  run kubectl "${ns[@]}" delete pod -l app=database --wait=true
  run kubectl "${ns[@]}" rollout status deployment/database --timeout=120s
  sql "SELECT id, name, track, members FROM teams WHERE name = 'Persistent Volume'" | tee /tmp/persisted.txt
  grep -q '(1 row)' /tmp/persisted.txt
} | tee test-results/k8s-4-persistence.txt
