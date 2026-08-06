# Decision baseline — Issue #216

**Issue:** https://github.com/dpkimball/dpk-ci/issues/216
**Base branch:** master
**Base SHA:** `88f269127fb69f34ab25e1035f8179cfc9099a6e`
**Assessed at:** 2026-08-06T22:59:37Z

## Current-state reconciliation

On current `master`, merged PR [#217](https://github.com/dpkimball/dpk-ci/pull/217) (`a24c4af`, 2026-08-04) already shipped the #216 scope and explicitly listed `Implements #216` in the PR body:

1. **`docs/security-audit-runner-pools.md`** — Done (disjoint labels) table includes `dpk-build` with `memoryai` / `memoryai-2`; Preflight section documents `./scripts/check-security-audit-ci-wait-runners.sh` and QA layout `~/CICD/<repo>-2`.
2. **`scripts/check-security-audit-ci-wait-runners.sh`** — Present; inventory includes `dpk-build`; exits non-zero when any in-scope consumer is `NEEDS_WORK` or `SKIP` (including missing dedicated online `ci-wait`).
3. **Runnable with `gh`** — Script uses `gh api` against `repos/dpkimball/<repo>/actions/runners` and workflow contents; header documents required `actions:read` / `contents:read`.

Supporting fleet alignment lives in `codev/specs/security-audit-consumer-alignment.md` (same PR). Earlier #212 established the `ci-wait` Wait pool pattern. No open PR overlaps this issue. No human issue comments after filing reverse or narrow the AC. Issue remains **open** because merge of #217 did not close it; functional AC text is already satisfied on master.

## Acceptance-criteria reconciliation

| Filed criterion | Status | Evidence | Rationale |
|-----------------|--------|----------|-----------|
| `docs/security-audit-runner-pools.md` lists dpk-build in the disjoint-label pilot table and documents QA `~/CICD/<repo>-2` + preflight | already_satisfied | `file:docs/security-audit-runner-pools.md`; `pr:https://github.com/dpkimball/dpk-ci/pull/217`; `commit:a24c4af` | Table row + Preflight + QA layout present on master |
| `scripts/check-security-audit-ci-wait-runners.sh` exits non-zero when any known consumer lacks an online `ci-wait` runner | already_satisfied | `file:scripts/check-security-audit-ci-wait-runners.sh`; `pr:https://github.com/dpkimball/dpk-ci/pull/217` | Missing dedicated online `ci-wait` → `NEEDS_WORK` → exit 1 |
| Script runnable with `gh` admin/read on consumer repos | already_satisfied | `file:scripts/check-security-audit-ci-wait-runners.sh` | Uses `gh api`; documents read scopes |

No `conflict` statuses. Remaining delivery work: Decision Integrity + verification evidence + delivery artifacts PR (no functional restore of already-shipped behavior).

## Decision integrity manifest

```json
{
  "schema_version": 1,
  "issue": 216,
  "base_ref": "master",
  "base_sha": "88f269127fb69f34ab25e1035f8179cfc9099a6e",
  "acceptance_criteria": [
    {
      "criterion": "docs/security-audit-runner-pools.md lists dpk-build in the disjoint-label pilot table and documents QA ~/CICD/<repo>-2 + preflight",
      "status": "already_satisfied",
      "evidence": [
        "file:docs/security-audit-runner-pools.md",
        "pr:https://github.com/dpkimball/dpk-ci/pull/217",
        "commit:a24c4af"
      ],
      "rationale": "Merged #217 added dpk-build to Done table and documented preflight + QA ~/CICD/<repo>-2 layout"
    },
    {
      "criterion": "scripts/check-security-audit-ci-wait-runners.sh exits non-zero when any known consumer lacks an online ci-wait runner",
      "status": "already_satisfied",
      "evidence": [
        "file:scripts/check-security-audit-ci-wait-runners.sh",
        "pr:https://github.com/dpkimball/dpk-ci/pull/217"
      ],
      "rationale": "Script inventories consumers including dpk-build; missing dedicated online ci-wait yields NEEDS_WORK and exit 1"
    },
    {
      "criterion": "Script runnable with gh admin/read on consumer repos",
      "status": "already_satisfied",
      "evidence": [
        "file:scripts/check-security-audit-ci-wait-runners.sh"
      ],
      "rationale": "Header and body use gh api for runners and workflow contents with documented read scopes"
    }
  ]
}
```
