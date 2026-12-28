#!/usr/bin/env bash
# Run capture.py in a container that already has a browser.
set -euo pipefail
cd "$(dirname "$0")/.."
docker run --rm --network host --shm-size=1g -v "$PWD:/repo" -w /repo -e SONAR_PASSWORD -e JENKINS_PASSWORD \
  mcr.microsoft.com/playwright/python:v1.63.0-noble \
  sh -c 'pip install -q --break-system-packages --root-user-action=ignore playwright==1.63.0 && exec python3 ci/capture.py "$@"' capture "$@"
