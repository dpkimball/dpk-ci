# Decision baseline — Issue #214

**Issue:** https://github.com/dpkimball/dpk-ci/issues/214
**Base branch:** master
**Base SHA:** `88f269127fb69f34ab25e1035f8179cfc9099a6e`
**Assessed at:** 2026-08-06T23:12:00Z

## Current-state reconciliation

On current `master`, merged PR [#215](https://github.com/dpkimball/dpk-ci/pull/215) (`44e2fb4`, 2026-08-03) shipped the dpk-ci fix and listed `Implements #214`:

1. **`configure-pypi-for-uv`** — writes `UV_INDEX_STRATEGY=unsafe-best-match` to `$GITHUB_ENV`.
2. **`deploy-qa` Install** — `uv sync … --index-strategy "${UV_INDEX_STRATEGY:-unsafe-best-match}"`.
3. **Consumer** — video-decipher [#22](https://github.com/dpkimball/video-decipher/pull/22) removed the temporary `ml-dtypes>=0.5` pin in favor of `onnx>=1.16,<1.19` (numpy`<2` conflict). Same initiative demonstrated the cross-index failure mode on `numpy` (private first-index only `2.2.6`) and success under `unsafe-best-match` installing `numpy==1.26.4`.

Issue #214 remains open (`Implements` not `Closes`). Open PR #222 is path-disjoint.

## Acceptance-criteria reconciliation

| Filed criterion | Status | Evidence | Rationale |
|-----------------|--------|----------|-----------|
| `configure-pypi-for-uv` sets `UV_INDEX_STRATEGY=unsafe-best-match` | already_satisfied | `file:.github/actions/configure-pypi-for-uv/action.yml`; `pr:https://github.com/dpkimball/dpk-ci/pull/215`; `commit:44e2fb4` | On master |
| `deploy-qa` `uv sync` passes `--index-strategy` (or inherits env) | already_satisfied | `file:.github/workflows/deploy-qa.yml`; `pr:https://github.com/dpkimball/dpk-ci/pull/215` | On master |
| Consumer needing `ml-dtypes>=0.5` (video-decipher) can `uv sync` … | superseded | `pr:https://github.com/dpkimball/video-decipher/pull/22` | Merged consumer decision removed `ml-dtypes>=0.5` requirement (onnx`<1.19`); exact filed constraint no longer applies |
| *(replacement)* Cross-index public resolution works for video-decipher on self-hosted CI with private PyPI | already_satisfied | fail run `30847713394` (no strategy; numpy first-index miss); success run `30849655916` (`+ numpy==1.26.4`, `+ ml-dtypes==0.5.4`, `UV_INDEX_STRATEGY=unsafe-best-match`); `pr:https://github.com/dpkimball/dpk-ci/pull/215` | Same problem class as filed AC3; numpy proves public fallback when private incomplete |

No unresolved `conflict`. Human confirmation requested only because adversarial cap hit before approve of this reconciliation framing.

## Decision integrity manifest

```json
{
  "schema_version": 1,
  "issue": 214,
  "base_ref": "master",
  "base_sha": "88f269127fb69f34ab25e1035f8179cfc9099a6e",
  "acceptance_criteria": [
    {
      "criterion": "configure-pypi-for-uv (or equivalent) sets UV_INDEX_STRATEGY=unsafe-best-match so private + public indexes are both considered for version selection",
      "status": "already_satisfied",
      "evidence": [
        "file:.github/actions/configure-pypi-for-uv/action.yml",
        "pr:https://github.com/dpkimball/dpk-ci/pull/215",
        "commit:44e2fb4"
      ],
      "rationale": "Merged #215 added UV_INDEX_STRATEGY=unsafe-best-match to GITHUB_ENV"
    },
    {
      "criterion": "deploy-qa uv sync passes --index-strategy unsafe-best-match (or inherits the env) so CI can install public wheels when private has an incomplete/older package",
      "status": "already_satisfied",
      "evidence": [
        "file:.github/workflows/deploy-qa.yml",
        "pr:https://github.com/dpkimball/dpk-ci/pull/215",
        "commit:44e2fb4"
      ],
      "rationale": "deploy-qa Install passes --index-strategy with env fallback"
    },
    {
      "criterion": "A consumer that needs ml-dtypes>=0.5 (video-decipher) can uv sync successfully on self-hosted CI with private PyPI configured",
      "status": "superseded",
      "evidence": [
        "pr:https://github.com/dpkimball/video-decipher/pull/22"
      ],
      "rationale": "Merged video-decipher #22 replaced ml-dtypes>=0.5 pin with onnx<1.19 due to numpy<2; exact filed constraint no longer present"
    },
    {
      "criterion": "Replacement: video-decipher self-hosted deploy-qa can resolve public package versions when private PyPI is incomplete/older (cross-index unsafe-best-match), as demonstrated by numpy 1.26.4",
      "status": "already_satisfied",
      "evidence": [
        "pr:https://github.com/dpkimball/dpk-ci/pull/215",
        "commit:44e2fb4",
        "file:.github/actions/configure-pypi-for-uv/action.yml"
      ],
      "rationale": "Fail run 30847713394 without index-strategy (numpy only 2.2.6 on first index); success run 30849655916 with UV_INDEX_STRATEGY installed numpy==1.26.4 and ml-dtypes==0.5.4"
    }
  ]
}
```
