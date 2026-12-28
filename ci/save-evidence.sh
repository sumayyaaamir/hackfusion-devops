#!/usr/bin/env bash
# Commit results to the "evidence" branch, one folder per workflow.
# Usage: ci/save-evidence.sh <folder> <source>
set -euo pipefail
folder=$1
source=$(realpath "$2")
url="https://x-access-token:${GH_TOKEN}@github.com/${GITHUB_REPOSITORY}.git"

save() {
  local work
  work=$(mktemp -d)
  git clone --quiet --depth 1 --branch evidence "$url" "$work" 2>/dev/null || {
    git init --quiet --initial-branch evidence "$work"
    git -C "$work" remote add origin "$url"
  }
  rm -rf "${work:?}/$folder"
  mkdir -p "$work/$folder"
  cp -r "$source/." "$work/$folder/"
  echo "Commit $GITHUB_SHA, run $GITHUB_SERVER_URL/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID" > "$work/$folder/SOURCE.txt"
  git -C "$work" config user.name "github-actions[bot]"
  git -C "$work" config user.email "41898282+github-actions[bot]@users.noreply.github.com"
  git -C "$work" add --all
  git -C "$work" commit --quiet -m "Results of the $folder workflow for ${GITHUB_SHA:0:7}"
  git -C "$work" push --quiet origin evidence
}

# Another workflow may push at the same moment, so try again from a fresh copy.
for attempt in 1 2 3 4 5; do
  save && exit 0
  echo "Attempt $attempt failed, trying again"
  sleep $((attempt * 5))
done
exit 1
