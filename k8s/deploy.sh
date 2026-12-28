#!/usr/bin/env bash
# Deploy the three tiers to the current cluster.
# Usage: k8s/deploy.sh [registry] [tag]     (default: hackfusion local)
set -euo pipefail
cd "$(dirname "$0")"
registry=${1:-hackfusion}
tag=${2:-local}

kubectl apply -f namespace.yaml -f configmap.yaml

if ! kubectl -n hackfusion get secret app-secrets >/dev/null 2>&1; then
  kubectl -n hackfusion create secret generic app-secrets \
    --from-literal=DB_PASSWORD="$(openssl rand -hex 16)" \
    --from-literal=SECRET_KEY="$(openssl rand -hex 32)" \
    --from-literal=ADMIN_PASSWORD="${ADMIN_PASSWORD:-$(openssl rand -hex 12)}"
fi

for tier in database backend frontend; do
  sed "s#image: hackfusion/\(.*\):local#image: ${registry}/\1:${tag}#" "$tier.yaml" | kubectl apply -f -
done
for tier in database backend frontend; do
  kubectl -n hackfusion rollout status "deployment/$tier" --timeout=240s
done
