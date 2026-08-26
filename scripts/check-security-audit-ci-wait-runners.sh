#!/usr/bin/env bash
# Fail if any in-scope Security Audit consumer is not fully ALIGNED.
# Usage: ./scripts/check-security-audit-ci-wait-runners.sh
# Requires: gh auth that can list self-hosted runners (repo admin / actions:read
# sufficient for the runners API) and contents:read for workflow files on each repo.
# Non-admin tokens often get HTTP 404 JSON without a `.runners` key — that is SKIP
# (and the script exits non-zero), not a jq crash.
#
# ALIGNED (see codev/specs/security-audit-consumer-alignment.md):
#   - Online runner with product-ci
#   - Online dedicated ci-wait runner (has ci-wait, does NOT have product-ci)
#   - Thin security-audit.yml calling security-audit-dispatch with runner: product-ci
set -euo pipefail

# Keep in sync with codev/specs/security-audit-consumer-alignment.md inventory.
REPOS=(
  bindb
  binder-sdk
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
  video-decipher
  audio_ai
  video_ai
  text_ai
  image_ai
  foreman
  dpk2
  binder-server
  dpk-infra
  binder-client
  dpk-workspace
  resume-pipeline
  pdp
  dpk-agent
)

aligned=0
needs_work=0
skipped=0

check_repo() {
  local repo="$1"
  local json gaps hit_pci hit_cw_dedicated wf content

  gaps=()
  # Capture body even on non-2xx (e.g. 404 Not Found when token lacks admin).
  json="$(gh api "repos/dpkimball/${repo}/actions/runners" 2>/dev/null || true)"
  if [[ -z "${json}" ]] || ! printf '%s' "${json}" | jq -e 'has("runners")' >/dev/null 2>&1; then
    echo "SKIP  ${repo} (cannot list runners — need actions:read/admin on repo)"
    skipped=$((skipped + 1))
    return
  fi

  hit_pci="$(printf '%s' "${json}" | jq -r '
    [.runners[]
      | select(.status == "online")
      | select(any(.labels[]; .name == "product-ci"))
      | .name] | first // empty
  ')"
  hit_cw_dedicated="$(printf '%s' "${json}" | jq -r '
    [.runners[]
      | select(.status == "online")
      | select(any(.labels[]; .name == "ci-wait"))
      | select(all(.labels[]; .name != "product-ci"))
      | .name] | first // empty
  ')"

  if [[ -z "${hit_pci}" ]]; then
    gaps+=("missing-product-ci-runner")
  fi
  if [[ -z "${hit_cw_dedicated}" ]]; then
    gaps+=("missing-dedicated-ci-wait-runner")
  fi

  wf="$(gh api "repos/dpkimball/${repo}/contents/.github/workflows/security-audit.yml" 2>/dev/null || true)"
  if [[ -z "${wf}" ]]; then
    gaps+=("missing-security-audit-workflow")
  else
    content="$(printf '%s' "${wf}" | jq -r '.content' | base64 -d 2>/dev/null || true)"
    if ! printf '%s' "${content}" | grep -q 'security-audit-dispatch'; then
      gaps+=("workflow-not-thin-dispatch")
    fi
    if printf '%s' "${content}" | grep -qE 'name:[[:space:]]*Wait for CI'; then
      gaps+=("stale-inline-wait")
    fi
    if ! printf '%s' "${content}" | grep -qE 'runner:[[:space:]]*product-ci'; then
      gaps+=("workflow-missing-runner-product-ci")
    fi
  fi

  if ((${#gaps[@]} == 0)); then
    echo "ALIGNED  ${repo} (product-ci=${hit_pci} ci-wait=${hit_cw_dedicated})"
    aligned=$((aligned + 1))
  else
    echo "NEEDS_WORK  ${repo}: ${gaps[*]}"
    needs_work=$((needs_work + 1))
  fi
}

for repo in "${REPOS[@]}"; do
  check_repo "${repo}"
done

echo
echo "aligned=${aligned} needs_work=${needs_work} skipped=${skipped}"
if (( needs_work > 0 || skipped > 0 )); then
  echo "Fix: see codev/specs/security-audit-consumer-alignment.md (Phase 1 runners, Phase 2 workflows)." >&2
  exit 1
fi
