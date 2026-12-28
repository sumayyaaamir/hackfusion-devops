#!/usr/bin/env bash
# Scan the images, the config files and the repository with Trivy.
# Exits with an error on any critical problem that has a fix.
# 0.69.3 is pinned on purpose: releases 0.69.4 to 0.69.6 were malicious.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p test-results

trivy() {
  docker run --rm -v /var/run/docker.sock:/var/run/docker.sock \
    -v trivy-cache:/root/.cache/trivy -v "$PWD:/repo:ro" -w /repo \
    aquasec/trivy:0.69.3 "$@"
}

status=0
for tier in frontend backend database; do
  image="${REGISTRY:-hackfusion}/$tier:${TAG:-local}"
  trivy image --quiet --scanners vuln --severity HIGH,CRITICAL --ignore-unfixed --format table "$image" \
    | tee "test-results/trivy-$tier.txt"
  trivy image --quiet --scanners vuln --severity CRITICAL --ignore-unfixed --exit-code 1 "$image" >/dev/null || {
    echo "FAILED: critical vulnerabilities in $image"
    status=1
  }
done

echo "Checking for committed secrets and unsafe configuration"
trivy fs --quiet --scanners secret,misconfig --severity CRITICAL --exit-code 1 --skip-dirs .git . \
  | tee test-results/trivy-config.txt || status=1
exit $status
