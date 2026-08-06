# Adversarial review — spec — Issue #214

**Target:** docs/issues/214/spec.md
**Reviewer:** issue-adversarial-reviewer
**model_tier:** fast

## Round 1

**At:** 2026-08-06T23:06:45Z
**Reviewer run_id:** 6dab44c0-4211-433a-adc9-a59fae630cb1
**model:** composer-2.5-fast

```yaml
round: 1
verdict: request_changes

findings:
  - severity: major
    description: >-
      AC1 and AC2 already_satisfied claims match master (configure-pypi-for-uv
      line 100 sets UV_INDEX_STRATEGY=unsafe-best-match; deploy-qa Install step
      line 167 passes --index-strategy with env fallback). AC3 is pre-checked
      [x] but diverges from filed issue AC3, which requires end-to-end proof that
      video-decipher can uv sync with ml-dtypes>=0.5 on self-hosted CI. The spec
      generalizes this to generic "consumer path can resolve" and cites post-#215
      green CI only. Decision baseline admits ml-dtypes pressure may be mitigated
      by consumer onnx pins; PR #215 left that test-plan item unchecked. Green
      "Video Decipher - Test and Build" runs prove Install dependencies succeeded
      but do not prove the ml-dtypes>=0.5 scenario unless the constraint is still
      present in the consumer lockfile/deps.
    recommendation: >-
      Do not mark AC3 already_satisfied until validation captures evidence tied
      to the filed criterion—e.g. confirm video-decipher still requires
      ml-dtypes>=0.5 and cite a post-#215 run (30854329996 or later) with Install
      dependencies logs showing public-index resolution—or explicitly split AC3
      into "mechanism shipped (dpk-ci)" vs "ml-dtypes>=0.5 end-to-end (consumer,
      verify or document N/A if dep constraint removed)" and leave the latter
      verification-pending.

  - severity: minor
    description: >-
      Test strategy smoke cites "successful video-decipher master Test and Build"
      without requiring a concrete run URL or the deploy-qa Install dependencies
      step outcome, making validation.md easy to overclaim.
    recommendation: >-
      Require validation.md to record run ID, workflow name, and Install
      dependencies step success (e.g. run 30854329996, deploy-qa / Test Video
      Decipher, Install dependencies=success) alongside the static rg checks for
      AC1/AC2.

  - severity: minor
    description: >-
      No conflict with merged PR #215—the spec correctly scopes delivery to
      docs/verification only and forbids re-editing shipped action/workflow
      files unless a regression is found. Open PR #222 is appropriately called
      out as disjoint.
    recommendation: >-
      Keep implementation steps 1–3 as written; ensure the delivery PR body
      references Implements #214 and states functional fix landed in #215 to
      avoid duplicate-change confusion.
```

## Round 2

**At:** 2026-08-06T23:10:30Z
**Reviewer run_id:** 91029af4-99a4-47ab-8693-aee04be134ea
**model:** composer-2.5-fast

```yaml
round: 2
verdict: request_changes

findings:
  - severity: major
    description: >-
      Round 1 major on AC3 overclaim is not resolved. The spec now cites run
      30854329996 and `+ ml-dtypes==0.5.4`, but filed AC3 requires proof that a
      consumer needing `ml-dtypes>=0.5` (video-decipher) can `uv sync` when
      private PyPI holds an older/incomplete copy. Run 30854329996 is at commit
      72a89765 whose message explicitly states "pin onnx<1.19 instead of
      ml-dtypes>=0.5"—the >=0.5 constraint was removed before this green run.
      The same PR history includes "re-run after publishing ml-dtypes 0.5.1 to QA
      PyPI", so 0.5.4 may resolve from private without exercising public-index
      fallback. Install success + installed version does not prove the filed
      cross-index resolution scenario.
    recommendation: >-
      Do not mark AC3 already_satisfied on run 30854329996 alone. Either (a)
      cite a post-#215 run while video-decipher still declared `ml-dtypes>=0.5`
      (pyproject/lock excerpt + Install log), (b) split AC3 into mechanism
      shipped (AC1/AC2) vs consumer ml-dtypes>=0.5 end-to-end and mark the
      latter verification-pending or N/A with dep-constraint evidence, or (c)
      reframe AC3 to the scenario actually evidenced (e.g. numpy 1.26 public
      resolution per the same run) and align with filed issue #214 text via
      issue comment—not silent spec drift.

  - severity: minor
    description: >-
      Round 1 minor is addressed: test strategy now requires concrete run ID,
      job name (`deploy-qa / Test Video Decipher`), step outcomes, and log
      excerpts for validation.md.
    recommendation: >-
      Keep the test-strategy checklist; apply the same rigor when writing
      validation.md (include dep-constraint excerpt if claiming AC3).

  - severity: minor
    description: >-
      AC1/AC2 already_satisfied claims match master (#215): line 100 of
      configure-pypi-for-uv sets UV_INDEX_STRATEGY=unsafe-best-match; deploy-qa
      Install passes --index-strategy with env fallback. Docs-only delivery
      scope, rollback, and #222 disjoint non-goal remain appropriate.
    recommendation: >-
      No change required for AC1/AC2 or delivery scope; focus revision on AC3
      evidence alignment only.
```

## Escalation note (Delivery)

Hard round cap for trivial = 2. After round 2, Delivery applied reviewer options (b)+(c):

- Filed `ml-dtypes>=0.5` AC → **superseded** (video-decipher PR #22).
- Replacement criterion → **already_satisfied** via fail run `30847713394` (no strategy; numpy first-index miss) and success run `30849655916` (`+ numpy==1.26.4`, `UV_INDEX_STRATEGY=unsafe-best-match`).

No round 3 without human authorization. Spec/decision-baseline updated; awaiting human decision.
