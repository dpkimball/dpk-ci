# Adversarial review — plan — Issue #224

**Target:** `docs/issues/224/plan.md`  
**Scope lock:** That plan document only (approved spec linked as dependency).  
**Mode:** adversarial-review-to-closure until two consecutive passes with P0 = none.

---

## Round 1

**At:** 2026-08-11T17:00:00Z  
**Decision:** `FAIL`

### P0 blockers

1. Phase 1 left plugin install as “decide in impl” — mergeable workflow would be ambiguous.
2. No merge-gate note that binder must require **both** `ci` and `ci-matrix` checks.
3. `dpk_ci_commit` provenance was underspecified (binder SHA vs workflow definition SHA).
4. Linux smoke on `ubuntu-latest` omitted headless display (`xvfb`).
5. Windows artifact naming allowed silent “fake installer” ambiguity.

### P1 risks

1. Hosted GUI smoke may only prove process start, not a painted window.
2. Branch protection updates require a human in GitHub settings.

### Concrete fixes applied

- Always run `install-plugins.sh` in matrix; normative stubs path documented.
- §1.1a Concurrent workflow merge gate.
- Publish job rules for `dpk_ci_commit` / `github.workflow_sha` + consumer `dpk_ci_sha`.
- `xvfb-run` for Linux smoke; honest Windows portable vs installer naming.

---

## Round 2

**At:** 2026-08-11T17:10:00Z  
**Decision:** `PASS`

### P0 blockers

none

### P1 risks

1. First matrix green may need Cargo feature / GPU lib tweaks on hosted runners — fix in follow-up commits on same branch.
2. AppImage tooling download in CI is network-dependent; pin tool versions in scripts when added.
3. Branch protection remains a human ops step after binder PR lands.

### Concrete fixes

none required for P0

---

## Round 3

**At:** 2026-08-11T17:15:00Z  
**Decision:** `PASS`

### P0 blockers

none

### P1 risks

(same as Round 2)

### Concrete fixes

none

---

## Closure

Two consecutive PASSes with P0 = none (Rounds 2–3). Plan status → **approved**. Implementation may proceed.
