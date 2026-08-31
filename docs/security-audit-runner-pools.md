---
title: Consumer inventory — Security Audit Wait vs product-CI pools
description: Inventory of repos and their alignment status for disjoint security-audit runner pools.
category: architecture
---
# Consumer inventory: Security Audit Wait vs product-CI pools (dpk-ci#211 / #216 / #218)

Canonical pattern (ALIGNED): see `codev/specs/security-audit-consumer-alignment.md`.
dpk-build pilot + preflight checker tracked by #216 (shipped via #217; keep this inventory and `scripts/check-security-audit-ci-wait-runners.sh` in sync).

## Done (disjoint labels — ALIGNED pilots)

| Repo | product-ci runners | ci-wait runners |
|------|--------------------|-----------------|
| bindb | memoryai | memoryai-2 |
| binder-sdk | memoryai | memoryai-2 |
| dpk-build | memoryai | memoryai-2 |

Product CI workflows use `runs-on: product-ci`. Thin audit HTTP client passes
`runner: product-ci` (template + dispatch input default).

## NEEDS_WORK (not yet ALIGNED)

Thin dispatch present but missing dedicated `ci-wait` and/or `runner: product-ci`
in the consumer workflow (and/or still sharing one runner for both labels).
Tracked by fleet epic #218.

- dpk-ci, binders, deciphers, `*_ai`, foreman, dpk2*, dpk-infra, binder-client,
  dpk-workspace, pdp, resume-pipeline, dpk-agent, …

## Preflight (full ALIGNED)

```bash
./scripts/check-security-audit-ci-wait-runners.sh
```

Requires `gh` auth that can **list self-hosted runners** (typically repo admin) and
read workflow contents on each inventory repo. Limited tokens may `SKIP` most
repos and exit non-zero — use an owner/admin account for a definitive fleet check.

Fails unless each in-scope repo has:

1. Online `product-ci` runner
2. Online **dedicated** `ci-wait` runner (`ci-wait` without `product-ci`)
3. Thin `security-audit.yml` with `runner: product-ci` (no inline Wait)

```bash
gh api "repos/dpkimball/<repo>/actions/runners" \
  --jq '.runners[] | "\(.name)\t\(.status)\t\(.labels|map(.name)|join(","))"'
```

QA layout: `~/CICD/<repo>` = product (`memoryai`, `product-ci`);
`~/CICD/<repo>-2` = Wait (`memoryai-2`, `ci-wait` only).
Install: `~/CICD/install-<repo>-runner-services.sh` (both dirs).

## Acceptance for fleet completion

See #218 and #211. Do not close #218 until in-scope consumers are ALIGNED.
