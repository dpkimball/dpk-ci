# Consumer inventory: Security Audit Wait vs product-CI pools (dpk-ci#211)

## Done (pilot — disjoint labels)

| Repo | product-ci runners | ci-wait runners |
|------|--------------------|-----------------|
| bindb | memoryai | memoryai-2 |
| dpk-sdk | memoryai | memoryai-2 |

Pilot product CI workflows use `runs-on: product-ci` (or reusable inputs set to `product-ci`).

## ci-wait label present (not yet product-ci isolated)

These have ≥1 online runner with `ci-wait` so Wait can schedule after
`security-audit-dispatch` requires `runs-on: ci-wait`. On **single-runner**
repos that label sits on the same machine as product CI (`self-hosted`) —
**shared eligible pool remains** until a second runner + `product-ci`
workflow migration.

Follow-up per repo: add/keep a dedicated `ci-wait` runner **without**
`product-ci`; label product runners `product-ci`; change CI `runs-on` to
`product-ci`.

- dpk-ci
- binder, apple-health-binder, garmin-binder, weather-binder, memory-binder, story-binder
- app-registry, workspace-host
- text-decipher, image-decipher
- audio_ai, video_ai, text_ai, image_ai
- foreman (has memoryai-2/3 — migrate labels next)
- keepsake, dpk2, dpk2-grpc, dpk-infra, dpk-client, dpk-workspace

## Acceptance for fleet completion

See dpk-ci#211 acceptance criteria (concurrent Waits, disjoint eligibility,
reboot persistence).
