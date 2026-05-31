# QA image lifecycle (as-built)

How container images reach QA today, and where GHCR fits.

## Why local registry for media pipelines

Dagster media services (text/image/video-decipher) use **`test-and-build-ai.yml`**. Builds push to the **local QA registry** (`192.168.86.47:30500`) because full build+push to GHCR on every PR/merge was too slow (~1h vs ~5–10m).

QA Helm values point at that registry from the node/kubelet perspective:

```yaml
# keepsake-infra charts/dagster-*-decipher/values-qa.yaml
image:
  repository: localhost:30500/text-decipher   # example
  tag: "sha-fe2b3f8"
```

Chart **defaults** (`values.yaml`) still say `ghcr.io/dpkimball/...` — that is the generic template, not what QA runs.

## Does media still go to GHCR?

**Design intent:** local first for speed, then promote the same `sha-*` tag to GHCR when ready.

**As-built today:** **GHCR promotion is not automated** for decipher media. After merge:

1. Image is on local registry (`sha-{short_sha}`).
2. `test-and-build-ai` opens a **keepsake-infra PR** with `localhost:30500/...`.
3. ArgoCD syncs QA from that PR.
4. **Nothing** automatically pushes that image to `ghcr.io/dpkimball/text-decipher` (etc.).

The planned second step was **`promote-image-to-ghcr.yml`** — **deprecated, unused** (no `workflow_call` in any repo).

## Three patterns in use (2026-05-31)

| Pattern | Services | Reusable workflow | QA image source | GHCR on merge? |
|---------|----------|-------------------|-----------------|----------------|
| **Local-first (media)** | text/image/video-decipher | `test-and-build-ai.yml` | `localhost:30500/{image}:sha-*` | No |
| **Local + GHCR promote (langgraph)** | keepsake-brain | `test-and-build-ai.yml` + inline job in `keepsake-brain/ci.yml` | `ghcr.io/.../keepsake-brain:sha-*` | Yes (brain-specific) |
| **Direct GHCR (apps)** | keepsake, foreman, dpk-dashboard | `build-qa-images-blue-green.yml` | `ghcr.io/...:qa-blue-{sha}` | Yes |

## Target: workflow library + one deployment pattern (Spec 0040)

**Goal:** `keepsake-images` hosts **many reusable workflows** (tier 1) that orchestrators (tier 2) compose. Every container repo uses the **same phase pattern**; consumers call `deploy-qa.yml` with a `service_profile`.

```
Tier 1 (atoms):  promote-local-to-ghcr, update-helm-values-qa, configure-pypi-for-uv, …
Tier 2 (compose): deploy-qa.yml  ← container QA orchestrator
Tier 3 (thin):    consumer ci.yml → workflow_call only
```

Shared pattern:

```
test → build → push-local → promote-ghcr (master) → update-helm PR (master)
```

| Profile | Services | QA pulls from |
|---------|----------|---------------|
| `decipher` | text/image/video-decipher | `localhost:30500` |
| `brain` | keepsake-brain | GHCR `sha-*` |
| `app-dual` | keepsake, foreman, dpk-dashboard | GHCR `qa-blue-{sha}` (same tags; legacy orchestrator retired after P5 parity) |

**Spec:** keepsake-codev [0040-unified-qa-image-deploy.md](https://github.com/dpkimball/keepsake-codev/blob/master/specs/0040-unified-qa-image-deploy.md).

Until implemented: treat **local registry as QA source of truth** for media; **GHCR is optional/manual**, not merge-gated.

## Related docs

- [test-and-build-ai-flow.md](../workflows/test-and-build-ai-flow.md) — build job details
- [reusable-workflows.md](../reusable-workflows.md) — workflow index
- ~~`promote-image-to-ghcr.yml`~~ — **deprecated**, do not call
