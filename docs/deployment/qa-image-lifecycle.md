# QA Image Lifecycle

Documents how Docker images flow from source change to QA environment across all service types. See `docs/reusable-workflows.md` for the workflow library catalog.

## Pattern (spec 0040)

All QA deploys follow the same logical pipeline. The **service profile** determines which registry the Helm values point to and whether promote is a hard dependency for the Helm PR.

```
push to master
  └── test
  └── build → local registry (192.168.86.47:30500/{image}:sha-{sha})
        ├── promote-local-to-ghcr  →  ghcr.io/{owner}/{image}:sha-{sha}  (required)
        │                             ghcr.io/{owner}/{image}:latest       (optional)
        └── update-helm-values-qa →  keepsake-infra PR
```

## Service profiles

| Profile | QA Helm registry | Promote blocks Helm? | Notes |
|---------|-----------------|----------------------|-------|
| `decipher` | `localhost:30500/{image}` (kubelet NodePort) | No | Helm + promote run in parallel after build |
| `brain` | `ghcr.io/{owner}/{image}` | Yes | Helm waits for promote to succeed |
| `app-single` | `ghcr.io/{owner}/{image}` | Yes | Brain pattern; P5 adds `app-dual` |

Profile is auto-detected when `service_profile` input is empty:
- `helm_chart_path` contains `"decipher"` → `decipher`
- `image_name == "keepsake-brain"` → `brain`
- otherwise → `app-single`

## As-built vs target (end of P2)

| Concern | Before (P1 opt-in) | After P2 (v2 default) |
|---------|--------------------|-----------------------|
| Promote logic | Inline in `keepsake-brain/ci.yml` | `promote-local-to-ghcr.yml` (tier 1) |
| Helm update | Inline in `test-and-build-ai.yml` | `update-helm-values-qa.yml` (tier 1) |
| Consumer call site | `test-and-build-ai.yml@master` | `deploy-qa.yml@master` (preferred) |
| `test-and-build-ai.yml` | Orchestrator | Thin alias for `deploy-qa.yml` |
| `promote-image-to-ghcr.yml` | Deprecated stub (exits 1) | **Deleted** (P2) |

## Current per-service state

### Dagster media services (text/image/video-decipher)

- **Profile:** `decipher`
- **Build:** `test-and-build-ai.yml` → local registry
- **QA Helm:** `localhost:30500/{image}:sha-{sha}`
- **GHCR:** Not yet automated (enabled when `deploy_qa_v2: true`)
- **Migration:** Add `deploy_qa_v2: true, service_profile: decipher` to call site (P4)

### keepsake-brain (LangGraph)

- **Profile:** `brain`
- **Build:** `test-and-build-ai.yml` → local registry
- **QA Helm:** `ghcr.io/dpkimball/keepsake-brain:sha-{sha}`
- **Promote:** Inline job in `keepsake-brain/ci.yml` (migrates to tier-1 in P3)
- **Migration:** Switch to `deploy-qa.yml` with `service_profile: brain` (P3)

### keepsake / dpk-dashboard / foreman (apps)

- **Profile:** `app-single` (frontend+backend = `app-dual`, P5)
- **Build:** `build-qa-images-blue-green.yml` → GHCR `qa-blue-{sha}`
- **Helm:** `update-qa-on-merge.yml` and `create-infra-pr.yml` (absorbed in P5)
- **Migration:** P5 adds `helm_scope: app-stack` to `update-helm-values-qa.yml`

## Migration phases

| Phase | Repo | Action |
|-------|------|--------|
| P1 (current) | keepsake-images | Tier-1 helpers + v2 inputs behind flag |
| P2 | keepsake-images | `deploy-qa.yml` canonical; alias; delete deprecated stub |
| P3 | keepsake-brain + keepsake-images | Brain → `deploy-qa`; alias `deploy_qa_v2` default flip |
| P4 | decipher ×3 | Explicit `service_profile: decipher`; verify GHCR mirror |
| P5 | keepsake-images + apps | `app-dual`; `app-stack` Helm; absorb `update-qa-on-merge` + `create-infra-pr` |
| P6 | keepsake-images + codev | Retire `build-qa-images-blue-green` |
