#!/bin/sh
# Run every suite, report every result, fail if any suite failed.
cd "$(dirname "$0")" || exit 1
results=${RESULTS_DIR:-/results}
status=0
python3 -m pytest playwright -v -p no:cacheprovider --junitxml="$results/playwright.xml" || status=1
python3 -m pytest selenium -v -p no:cacheprovider --junitxml="$results/selenium.xml" || status=1
(cd pylenium && /opt/pylenium/bin/python -m pytest -v -p no:cacheprovider --junitxml="$results/pylenium.xml") || status=1
exit $status
