---
title: QA Image Lifecycle
description: How Docker images flow from source change to QA environment across all service types.
category: deployment
---
# QA Image Lifecycle

Documents how Docker images flow from source change to QA environment across all service types. See `docs/reusable-workflows.md` for the workflow library catalog. For **which Python profile to pick** (Library vs Service) and the adoption checklist, see [deploy-families.md](deploy-families.md).

## Pattern (spec 0040)

All QA deploys follow the same logical pipeline. The **service profile** determines which registry the Helm values point to and whether promote is a hard dependency for the Helm PR.

```text
push to master
  └── test
  └── build → local registry (192.168.86.47:30500/{image}:sha-{sha})
        ├── promote-local-to-ghcr  →  ghcr.io/{owner}/{image}:sha-{sha}  (required)
        │                             ghcr.io/{owner}/{image}:latest       (optional)
        └── update-helm-values-qa →  dpk-infra PR (merge → ArgoCD sync)
```

## Service profiles

| Profile | QA Helm registry | Promote blocks Helm? | Notes |
|---------|-----------------|----------------------|-------|
| `decipher` | `localhost:30500/{image}` (kubelet NodePort) | No | Helm + promote run in parallel after build |
| `brain` | `ghcr.io/{owner}/{image}` | Yes | Backward-compatible alias for `app-single` |
| `app-single` | `ghcr.io/{owner}/{image}` | Yes | Helm waits for promote to succeed; P5 adds `app-dual` |

Profile is auto-detected when `service_profile` input is empty:
- `image_name == "dpk-agent"` → `app-single` (takes precedence over path heuristics)
- `helm_chart_path` contains `"decipher"` → `decipher`
- otherwise → `app-single`

Explicit `service_profile: brain` remains accepted and behaves exactly like `app-single`.

## Workflow library (as-built)

| Tier | Workflow | Role |
|------|----------|------|
| 1 | `promote-local-to-ghcr.yml` | Pull `sha-*` from local registry → push GHCR (required tag + optional mutable) |
| 1 | `update-helm-values-qa.yml` | Bump `values-qa.yaml` in dpk-infra → automated PR |
| 2 | `deploy-qa.yml` | Canonical orchestrator (test, build, promote, helm v2) |
| 2 | `deploy-qa-app-dual.yml` | App-stack orchestrator (blue/green build + Helm PR) — P5 |
| 2 | `test-and-build-ai.yml` | Thin alias → `deploy-qa.yml` (`deploy_qa_v2: true` default) |

**Consumer repos** call `deploy-qa.yml@master` with `secrets: inherit` and **job-level** `permissions` on the `uses` job (`contents: read`, `packages: write`, `pull-requests: write`). The reusable workflow declares optional `HUGGINGFACE_HUB_TOKEN` when tests need it. Nested `uses` jobs inside `deploy-qa.yml` must use FQCN paths (`dpkimball/dpk-ci/.../...@master`), not `./` relative paths.

## Current per-service state (2026-07-28)

| Service | CI consumer | Profile | QA deploy status |
|---------|-------------|---------|------------------|
| **dpk-agent** | `dpk-agent/ci.yml` → `deploy-qa` | `app-single` (auto) | **Live** — `ghcr.io/dpkimball/dpk-agent:sha-bf6c130` (infra merged) |
| **text-decipher** | `test-and-build.yml` → `deploy-qa` | `decipher` | **Live** — `localhost:30500/text-decipher:sha-0645f88` (infra merged) |
| **image-decipher** | `test-and-build.yml` → `deploy-qa` | `decipher` | **Live** — `localhost:30500/image-decipher:sha-2a7b53d` |
| **video-decipher** | `test-and-build.yml` → `deploy-qa` | `decipher` | **Live** — `localhost:30500/video-decipher:sha-873e539` |
| **keepsake-image-sd** | `docker-build.yml` → `deploy-qa` | `app-single` | **Live** — `charts/keepsake-sd-api/values-qa.yaml` (package CI separate: `test-build-publish-python-package`) |
| **foreman / keepsake** | `update-qa-on-merge*.yml` → `deploy-qa-app-dual` | `app-dual` | **Live** — infra `qa-blue-1aea274` / `qa-blue-725042b` merged |
| **dpk-dashboard** | `update-qa-on-merge.yml` → `deploy-qa-app-dual` (`skip_build`) | `app-dual` | **Live** — Helm-only on merge (#24) |

Decipher services on `deploy-qa` also promote to GHCR on master push (mirror); QA pods pull from `localhost:30500` per Helm values.

## app-dual variants

| Consumer | Build timing | `deploy-qa-app-dual` mode |
|----------|--------------|---------------------------|
| foreman, keepsake | On merge (blue/green) | Full build + Helm (`skip_build: false`) |
| dpk-dashboard | On PR (`build-and-push.yml`) | Helm only (`skip_build: true`, `image_tag: qa-blue-{short}`) |

## Migration phases

| Phase | Status | Repo / action |
|-------|--------|----------------|
| P1 | Done | Tier-1 helpers + v2 flag |
| P2 | Done | `deploy-qa.yml` canonical; alias; delete `promote-image-to-ghcr.yml` |
| P3 | Done | Brain → `deploy-qa`; alias default `deploy_qa_v2: true`; fixes #135–#137, brain #41 |
| P4 | Done | decipher ×3 → `deploy-qa` + `service_profile: decipher` |
| P5 | Done | `deploy-qa-app-dual.yml` + `skip_build`; foreman, keepsake, dpk-dashboard on master |
| P6 | Done | Deleted `update-qa-on-merge.yml`, `create-infra-pr.yml`; `build-qa-images-blue-green` is tier-1 build-only |

Spec / plan: `dpk-handbook` **0040** (`integrated`).
