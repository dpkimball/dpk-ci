# Spec — Issue #216

**Issue:** https://github.com/dpkimball/dpk-ci/issues/216
**Owner:** cursor-delivery
**Status:** approved
**Complexity tier:** trivial

## Problem

`security-audit-dispatch` Wait jobs need `runs-on: ci-wait`. Without an online dedicated `ci-wait` runner (and without inventory/preflight), Security Audit can stay queued forever (observed on dpk-build). Issue #216 asked for docs + an automated preflight so the miss cannot recur silently.

## Goals

- n/a — trivial: filed ACs are **already_satisfied** on `master` via merged PR #217. Delivery verifies evidence and records artifacts under `docs/issues/216/`.

## Non-goals

- n/a — trivial: no fleet runner registration on the QA box; no expanding ALIGNED beyond verifying #216 AC; no closing #218.

## Architecture

- n/a — trivial: reuse existing `docs/security-audit-runner-pools.md` and `scripts/check-security-audit-ci-wait-runners.sh` from #217 / `codev/specs/security-audit-consumer-alignment.md`. Do not fork a second preflight.

## Risks

| Risk | Mitigation |
|------|------------|
| Re-implementing already-shipped files and causing drift | Treat ACs as already_satisfied; PR is verification + delivery docs only unless a real gap is found |
| Preflight fails fleet-wide (many NEEDS_WORK) and looks like #216 regression | Document that exit 1 for unfinished fleet is expected under #218; #216 only requires the checker exists and fails on missing `ci-wait` |

## Acceptance Criteria

- [x] `docs/security-audit-runner-pools.md` lists dpk-build in the disjoint-label pilot table and documents QA `~/CICD/<repo>-2` + preflight *(already on master)*
- [x] `scripts/check-security-audit-ci-wait-runners.sh` exits non-zero when any known consumer lacks an online `ci-wait` runner *(already on master)*
- [x] Script runnable with `gh` admin/read on consumer repos *(already on master)*

## Test Strategy

- Unit: `bash -n scripts/check-security-audit-ci-wait-runners.sh`; `shellcheck` if available
- Integration: run script with a `gh` account that can list runners (`actions:read`) and read workflow contents (`contents:read`) on every inventory repo. Record the account used in `validation.md`. Exit **0** is expected when the fleet is fully ALIGNED; exit **1** is valid when any `NEEDS_WORK` or `SKIP` line appears. A jq crash / unexpected exit (e.g. 5) indicates auth/API shape problems — not AC satisfaction.
- Acceptance / smoke:
  - Doc: `dpk-build` in Done table; Preflight section; QA `~/CICD/<repo>-2` documented
  - Script: `dpk-build` present in `REPOS=()`
  - Live output: an `ALIGNED  dpk-build` line **or** a `NEEDS_WORK  dpk-build` line containing `missing-dedicated-ci-wait-runner`
  - Structural AC2: cite script logic that maps missing dedicated online `ci-wait` → gap → non-zero exit
- Deploy verification: none (docs/tooling only)

## Implementation + rollback

1. Keep existing master files; add `docs/issues/216/*` delivery artifacts.
2. Optionally add a one-line cross-link in `docs/security-audit-runner-pools.md` noting #216 if helpful for discoverability — only if it does not change meaning.
3. Verify script syntax + run once; capture output in `validation.md`.
4. Open PR with `Implements #216`; do not merge; do not close the issue from this agent.

**Rollback:** revert the delivery PR; leave #217 artifacts on master untouched.
