# Spec — Issue #214

**Issue:** https://github.com/dpkimball/dpk-ci/issues/214
**Owner:** cursor-delivery
**Status:** draft
**Complexity tier:** trivial

## Problem

Self-hosted CI that configures private PyPI as the primary uv index failed to resolve newer/compatible public versions when an older or incomplete package existed only on the private index (uv default first-index strategy). That blocked consumers such as video-decipher during `uv sync` / deploy-qa (filed exemplar: `ml-dtypes`; observed twin: `numpy` when private only mirrored `2.2.6`).

## Goals

- n/a — trivial: AC1/AC2 **already_satisfied** on `master` via merged PR #215. AC3 filed wording (`ml-dtypes>=0.5` constraint) is **superseded** by video-decipher #22 (onnx`<1.19` instead of requiring `ml-dtypes>=0.5`); the underlying cross-index resolution intent is **already_satisfied** with before/after CI evidence (numpy `1.26.4` from public under `unsafe-best-match`). Delivery records artifacts under `docs/issues/214/`.

## Non-goals

- n/a — trivial: mirroring every public transitive dep onto QA PyPI; restoring consumer `ml-dtypes>=0.5` solely to re-prove an exemplar; stacking onto PR #222; re-editing shipped action/workflow unless a regression is found; agent merge/close.

## Architecture

- n/a — trivial: reuse `configure-pypi-for-uv` + `deploy-qa` Install from #215.

## Risks

| Risk | Mitigation |
|------|------------|
| Silent drift from filed AC3 wording | Decision baseline marks exact `ml-dtypes>=0.5` constraint as superseded by merged video-decipher #22; replacement criterion is cross-index public resolution with CI evidence |
| Claiming private→public fallback without proof | Cite fail run without `--index-strategy` + success run installing `numpy==1.26.4` while private first-index only had `2.2.6` |

## Acceptance Criteria

- [x] `configure-pypi-for-uv` sets `UV_INDEX_STRATEGY=unsafe-best-match` *(#215 / master)*
- [x] `deploy-qa` `uv sync` passes `--index-strategy` (or inherits env) *(#215 / master)*
- [x] Cross-index public version selection works for a consumer on self-hosted CI with private PyPI *(replacement for superseded filed `ml-dtypes>=0.5` exemplar)*:
  - Fail without strategy: [30847713394](https://github.com/dpkimball/video-decipher/actions/runs/30847713394) — `uv sync` without `--index-strategy`; resolver reports only `numpy==2.2.6` on first index and hints `unsafe-best-match`
  - Success with strategy: [30849655916](https://github.com/dpkimball/video-decipher/actions/runs/30849655916) — `UV_INDEX_STRATEGY=unsafe-best-match`; Install dependencies success; `+ numpy==1.26.4` and `+ ml-dtypes==0.5.4`

## Test Strategy

- Static AC1/AC2: `rg` on `configure-pypi-for-uv/action.yml` and `deploy-qa.yml`.
- AC3 replacement: record both run IDs above in `validation.md` with job `deploy-qa / Test Video Decipher`, step outcomes, and log excerpts (`first index` failure hint; success `+ numpy==1.26.4`).
- Deploy: none for this docs/verification PR.

## Implementation + rollback

1. Keep master functional files; add `docs/issues/214/*`.
2. Do not re-edit shipped action/workflow unless regression vs AC1/AC2.
3. PR `Implements #214`; note functional fix in #215; do not merge/close.

**Rollback:** revert delivery PR; leave #215 untouched.
