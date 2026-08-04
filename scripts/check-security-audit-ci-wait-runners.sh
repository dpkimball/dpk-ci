#!/usr/bin/env bash
# Fail if any known Security Audit consumer lacks an online ci-wait runner.
# Usage: ./scripts/check-security-audit-ci-wait-runners.sh
# Requires: gh auth with actions:read on each repo.
set -euo pipefail

# Keep in sync with docs/security-audit-runner-pools.md (pilots + ci-wait list).
REPOS=(
  bindb
  dpk-sdk
  dpk-build
  dpk-ci
  binder
  apple-health-binder
  garmin-binder
  weather-binder
  memory-binder
  story-binder
  app-registry
  workspace-host
  text-decipher
  image-decipher
  audio_ai
  video_ai
  text_ai
  image_ai
  foreman
  dpk2
  dpk2-grpc
  dpk-infra
  dpk-client
)

missing=0
ok=0
skipped=0

for repo in "${REPOS[@]}"; do
  json="$(gh api "repos/dpkimball/${repo}/actions/runners" 2>/dev/null || true)"
  if [[ -z "${json}" ]]; then
    echo "SKIP  ${repo} (cannot list runners — permissions or missing repo)"
    skipped=$((skipped + 1))
    continue
  fi
  hit="$(printf '%s' "${json}" | jq -r '
    [.runners[]
      | select(.status == "online")
      | select(any(.labels[]; .name == "ci-wait"))
      | .name] | first // empty
  ')"
  if [[ -z "${hit}" ]]; then
    echo "MISSING ci-wait online runner: ${repo}"
    missing=$((missing + 1))
  else
    echo "OK     ${repo} (${hit})"
    ok=$((ok + 1))
  fi
done

echo
echo "ok=${ok} missing=${missing} skipped=${skipped}"
if (( missing > 0 )); then
  echo "Fix: register ~/CICD/<repo>-2 as memoryai-2 with --labels ci-wait (see docs/security-audit-runner-pools.md)." >&2
  exit 1
fi
