# Adversarial spec review — Issue #216

## Round 1

- **model_tier:** fast
- **model:** composer-2.5-fast (resolve_model preferred ollama:mistral:latest; Task slug used fallback)
- **target:** docs/issues/216/spec.md
- **at:** 2026-08-06T23:05:00Z

```yaml
target_path: /Volumes/KeepsakeSSD/dpk-workspace/dpk-ci/docs/issues/216/spec.md
round: 1
verdict: approve

findings:
  - severity: minor
    description: Test strategy assumes "fleet-wide non-zero while #218 NEEDS_WORK remains," but a live ./scripts/check-security-audit-ci-wait-runners.sh run on current master (with owner gh auth) reports aligned=28 needs_work=0 and exit 0 — including dpk-build ALIGNED. Stale guidance could cause delivery to treat a successful run as insufficient evidence.
    recommendation: Update Test Strategy / smoke to state exit 0 is expected when the fleet is ALIGNED; exit 1 is also valid when NEEDS_WORK or SKIP lines appear. Record which outcome was observed in validation.md.

  - severity: minor
    description: AC3 verification is underspecified. Issue wording says "gh admin/read"; script header requires actions:read + contents:read. With dpkimball-cursor (repo scope, no runner-list on some repos), gh api returns non-empty 404 JSON and the script jq-crashes (exit 5) instead of the documented SKIP/exit-1 path — even though owner auth runs cleanly end-to-end.
    recommendation: Require validation.md to note the gh account used and that runner-list + workflow read must succeed on all REPOS. Treat jq crash / exit 5 as an auth or script-robustness signal, not AC satisfaction.

  - severity: minor
    description: Test strategy proves "checker runs" but does not explicitly tie output to filed AC2 (missing dedicated online ci-wait → non-zero). With the fleet currently ALIGNED, live verification only exercises the exit-0 path; negative behavior is inferred from code review of lines 77–78 and 112–114.
    recommendation: Add smoke assertions — grep dpk-build in script REPOS, confirm an ALIGNED dpk-build line (or a NEEDS_WORK line containing missing-dedicated-ci-wait-runner), and cite script path in validation.md as structural evidence for AC2.
```

**Delivery response:** Spec Test Strategy updated for minors. No blockers/majors. Proceed (trivial → no separate plan).
