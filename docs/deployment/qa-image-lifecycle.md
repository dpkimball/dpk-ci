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

## Target: consistent deployment

Goal: one understandable path — build → test → promote to GHCR → bump keepsake-infra — without an hour-long merge cycle.

**Not done yet.** Options to decide:

- Extend `test-and-build-ai` master merge with a fast promote job (pull local `30500`, push GHCR `sha-*`, like langgraph).
- Or align langgraph charts to `localhost:30500` and drop GHCR for all AI services.
- Or adopt `build-qa-images-blue-green` pattern only where full rebuild+GHCR is acceptable.

Until then: treat **local registry as QA source of truth** for media; **GHCR as optional/manual**, not merge-gated.

## Related docs

- [test-and-build-ai-flow.md](../workflows/test-and-build-ai-flow.md) — build job details
- [reusable-workflows.md](../reusable-workflows.md) — workflow index
- ~~`promote-image-to-ghcr.yml`~~ — **deprecated**, do not call
