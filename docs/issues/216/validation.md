# Validation — Issue #216

**Issue:** https://github.com/dpkimball/dpk-ci/issues/216
**PR:** https://github.com/dpkimball/dpk-ci/pull/222
**Spec:** docs/issues/216/spec.md
**Plan:** n/a — trivial (folded into spec)
**run_id:** CA0B445C-D1A9-4D0E-BF7D-5B6965A6A6FA
**At:** 2026-08-06T23:03:07Z

## Commands executed

```bash
bash -n scripts/check-security-audit-ci-wait-runners.sh
rg -n "dpk-build" docs/security-audit-runner-pools.md scripts/check-security-audit-ci-wait-runners.sh
rg -n "CICD/<repo>-2|check-security-audit-ci-wait" docs/security-audit-runner-pools.md

# Limited-token path (dpkimball-cursor) — expects SKIP + exit 1, no jq crash
gh auth switch -u dpkimball-cursor
./scripts/check-security-audit-ci-wait-runners.sh
# → cursor_exit=1; aligned=2 needs_work=0 skipped=26

# Admin-capable path (dpkimball) — definitive fleet check
gh auth switch -u dpkimball
./scripts/check-security-audit-ci-wait-runners.sh
# → dpkimball_exit=0; aligned=28 needs_work=0 skipped=0
# → ALIGNED  dpk-build (product-ci=memoryai ci-wait=memoryai-2)

gh auth switch -u dpkimball-cursor
```

## Outputs (summary)

- Syntax: `bash -n` OK.
- Docs: `dpk-build` in Done table; Preflight section; `~/CICD/<repo>-2` documented; #216 cross-link added.
- Script inventory includes `dpk-build`.
- **Account `dpkimball`:** exit **0**, `ALIGNED  dpk-build (product-ci=memoryai ci-wait=memoryai-2)`, fleet `aligned=28`.
- **Account `dpkimball-cursor`:** exit **1** via SKIP (404 without `.runners`); no jq crash after harden. Demonstrates non-zero when runners cannot be listed.
- Structural AC2: `scripts/check-security-audit-ci-wait-runners.sh` lines mapping missing dedicated online `ci-wait` → `missing-dedicated-ci-wait-runner` → `needs_work` → exit 1.

## Acceptance criteria evidence

| Criterion | Result | Evidence |
|-----------|--------|----------|
| Docs list dpk-build + QA `~/CICD/<repo>-2` + preflight | pass | `file:docs/security-audit-runner-pools.md` (Done table + Preflight + QA layout); shipped in #217, clarified #216 link this PR |
| Script exits non-zero when consumer lacks online `ci-wait` | pass | `file:scripts/check-security-audit-ci-wait-runners.sh` (gap → exit 1); live ALIGNED path with `dpkimball` shows dpk-build has dedicated `ci-wait` |
| Script runnable with `gh` admin/read | pass | Live run with `dpkimball` exit 0; header documents admin/actions:read; SKIP harden for non-admin 404 JSON |

## Screenshots / artifacts

- `/tmp/ci-wait-preflight-dpkimball.txt` (local; summarized above)
- `/tmp/ci-wait-preflight-cursor.txt` (local; summarized above)
- Delivery: `docs/issues/216/*`

## Deploy

- Ran: no — docs/tooling only; no `make b` / cluster deploy required for dpk-ci docs+script change
- Not deployed because: no runtime service image; consumers pick up docs/script via merge

## Remaining / known gaps

- Fleet epic #218 remains separate; this issue does not expand ALIGNED inventory.
- Cursor-bot tokens without runner-list admin will SKIP; operators should use an admin-capable `gh` account for preflight.

## Artifact integrity manifest

```json
{
  "schema_version": 1,
  "issue": 216,
  "tier": "trivial",
  "claims": [
    {
      "statement": "docs/security-audit-runner-pools.md lists dpk-build and documents QA ~/CICD/<repo>-2 + preflight",
      "status": "pass",
      "source": "file:docs/security-audit-runner-pools.md"
    },
    {
      "statement": "Preflight script maps missing dedicated online ci-wait to non-zero exit",
      "status": "pass",
      "source": "file:scripts/check-security-audit-ci-wait-runners.sh"
    },
    {
      "statement": "Delivery decision baseline records ACs already_satisfied via merged PR #217 with verification this run",
      "status": "pass",
      "source": "file:docs/issues/216/decision-baseline.md"
    },
    {
      "statement": "Adversarial spec review approved (trivial round 1)",
      "status": "pass",
      "source": "file:docs/issues/216/adversarial-spec-review.md"
    }
  ]
}
```
