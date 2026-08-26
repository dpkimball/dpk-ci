---
id: security-audit-consumer-alignment
title: Security Audit consumer fleet alignment
status: ready
created: 2026-08-04
owner: dpk-ci
github_issue: https://github.com/dpkimball/dpk-ci/issues/218
related:
  - https://github.com/dpkimball/dpk-ci/issues/211
  - https://github.com/dpkimball/dpk-ci/issues/216
  - https://github.com/dpkimball/dpk-build/issues/51
  - docs/security-audit-runner-pools.md
  - docs/reusable-workflows.md
  - ../../security-audit/workflows/templates/security-audit-pr.yml
---

# Security Audit consumer fleet alignment

## Purpose

Apply **Security Audit the same way** to every in-scope DPK consumer repository. Today only a three-repo pilot matches the durable pattern; the rest call the thin dispatch with incomplete runner labeling and risk Wait forever-queued or CI/Wait deadlock under concurrency.

This spec is the contract for fleet cutover. Implementation is phased; this issue stays **Open** until in-scope consumers are **ALIGNED** (or explicitly OUT_OF_SCOPE with rationale).

## Problem

| Gap | Effect |
|-----|--------|
| Single runner labeled only `ci-wait` (or bare `self-hosted`) | Product CI and Wait share eligibility → starvation / circular wait (#211) |
| Thin workflow omits `runner: product-ci` | Audit HTTP client defaults to `self-hosted` and can land on the Wait runner |
| Stale inline `Wait for CI` in consumer workflow | Duplicate Wait; out of sync with `security-audit` template |
| Missing `ci-wait` runner | `security-audit / Wait for CI` stays **queued** with empty runner name |
| Missing consumer workflow | Repo never audited on PR / default-branch push |

Observed: `dpk-build` PRs starved until `memoryai-2` (`ci-wait`) was registered and product CI moved to `product-ci`.

## Canonical pattern (ALIGNED)

Every **in-scope consumer** MUST match the bindb / binder-sdk / dpk-build pilot:

### 1. Thin consumer workflow

File: `.github/workflows/security-audit.yml`

- Generated from `security-audit/workflows/templates/security-audit-pr.yml` (sync; do not hand-fork).
- Calls only `dpkimball/dpk-ci/.github/workflows/security-audit-dispatch.yml@master`.
- **No** inline Wait / poll / dispatch to `security-audit` Actions.
- Inputs:
  - `repository_name`, `github_repository`, `classification` (from registry)
  - **`runner: product-ci`** (required — must be in template defaults so sync cannot omit)

### 2. Disjoint QA runners

| Runner dir (QA `~/CICD/`) | Agent name | Required labels | Role |
|---------------------------|------------|-----------------|------|
| `<repo>` | `memoryai` | `self-hosted`, `Linux`, `X64`, **`product-ci`** | Product CI + thin audit HTTP client |
| `<repo>-2` | `memoryai-2` | `self-hosted`, `Linux`, `X64`, **`ci-wait`** | Dispatch **Wait for CI only** |

Rules:

- The `ci-wait` runner MUST NOT also carry `product-ci`.
- Product CI workflows (`ShellCheck`, Rust/Python test, etc.) MUST use `runs-on: product-ci` (not bare `self-hosted`).
- Install script `~/CICD/install-<repo>-runner-services.sh` covers **both** dirs; prefer systemd; `nohup ./run.sh` acceptable until sudo install.

### 3. Org/repo secrets and vars

Unchanged, required for HTTP path:

- `vars.SECURITY_AUDIT_API_URL`
- `secrets.SECURITY_AUDIT_API_KEY`

### 4. Preflight

`scripts/check-security-audit-ci-wait-runners.sh` (evolve to full ALIGNED checks):

- Online runner with `ci-wait` and **without** `product-ci`
- Online runner with `product-ci`
- Consumer workflow is thin dispatch with `runner: product-ci`

Exit non-zero on any in-scope miss.

## Out of scope

| Repo / surface | Why |
|----------------|-----|
| `dpkimball/security-audit` | Owns gate + worker; not a thin consumer — do not overwrite with the PR template |
| `foreman`, `keepsake*`, `binder-cloud` (optional defer) | May follow same runner pattern when included; call out explicitly if deferred |
| Rewriting scanner / K8s worker logic | Owned by security-audit service specs |
| GitHub-hosted (`ubuntu-latest`) for Wait | Forbidden for this fleet — Wait stays on QA `ci-wait` |

## Inventory buckets

| Bucket | Meaning |
|--------|---------|
| **ALIGNED** | Thin + `runner: product-ci` + dedicated `ci-wait` + `product-ci` product CI |
| **NEEDS_WORK** | Has (or should have) consumer audit but fails one or more ALIGNED checks |
| **OUT_OF_SCOPE** | Explicitly excluded in this pass |

### Baseline (2026-08-04 scan)

**ALIGNED (pilot):** `bindb`, `binder-sdk`, `dpk-build`

**NEEDS_WORK (thin workflow, incomplete pools / runner input):**  
`dpk-ci`, `binder`, `apple-health-binder`, `garmin-binder`, `weather-binder`, `memory-binder`, `story-binder`, `app-registry`, `workspace-host`, `text-decipher`, `image-decipher`, `video-decipher`, `audio_ai`, `video_ai`, `text_ai`, `image_ai`, `foreman`, `dpk2`, `binder-server`, `dpk-infra`, `binder-client`, `dpk-workspace`, `pdp`, …

**NEEDS_WORK (missing ci-wait and/or product-ci labeling):**  
`resume-pipeline`, `dpk-agent`, …

**NEEDS_WORK (no consumer workflow):**  
`repo-dashboard` (confirm registry membership before adding)

**OUT_OF_SCOPE / special:**  
`security-audit` (service repo)

_Regenerate status with the preflight script; do not hand-edit ALIGNED cells without evidence._

## Rollout phases

### Phase 0 — Spec + enforcement tooling (this epic)

1. Land this spec + `github_issue`.
2. Update shared template to default `runner: product-ci`.
3. Expand preflight to full ALIGNED criteria; document in `docs/security-audit-runner-pools.md`.
4. Keep #211 as the dispatch-side constraint; this epic is consumer cutover.

### Phase 1 — Ops: runners (QA)

For each NEEDS_WORK repo lacking a dedicated `ci-wait` runner:

1. Register `~/CICD/<repo>-2` as `memoryai-2` with `--labels ci-wait`.
2. Ensure `memoryai` has `product-ci` (API label or reconfigure).
3. Update `install-*-runner-services.sh`; note reboot persistence (systemd).

Batch by family: binders → deciphers → `*_ai` → dpk-\* → services.

### Phase 2 — Workflow PRs (per repo)

On **one open feature branch per repo** (no parallel branches):

1. Sync `security-audit.yml` from template (with `runner: product-ci`).
2. Change product CI `runs-on` / reusable inputs to `product-ci`.
3. Open PR with `Implements #<consumer-issue or this epic>` as appropriate.
4. Verify: ShellCheck/tests schedule on `product-ci`; Security Audit Wait on `ci-wait`; audit job completes.

### Phase 3 — Close the loop

1. Preflight `ok` for all in-scope repos.
2. Inventory table shows ALIGNED only (or documented OUT_OF_SCOPE).
3. Update `docs/security-audit-runner-pools.md` pilot table → full fleet table.
4. Only then consider #218 acceptance complete (do not close for “first batch done”).

## Non-goals

- Merging consumer PRs without human ask
- Manual QA cluster kubectl changes
- Lowering classification / skipping audits to green CI

## Success metrics

- Zero open consumer PRs with Security Audit **queued** and empty `runner_name` due to missing `ci-wait`
- Concurrent PRs across ≥2 consumers: Wait does not block product CI on the same runner
- New consumer onboarding checklist requires ALIGNED preflight before first protected-branch PR

## References

- dpk-ci#211 — disjoint Wait vs product-CI pools
- dpk-ci#216 / #217 — dpk-build pool docs + early preflight
- Template: `security-audit/workflows/templates/security-audit-pr.yml`
- Dispatch: `dpk-ci/.github/workflows/security-audit-dispatch.yml`
