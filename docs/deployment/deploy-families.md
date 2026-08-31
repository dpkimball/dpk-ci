---
title: Deploy families (Python-first)
description: How product repos choose a consistent CI/CD path using Library, Service, or DualApp profiles.
category: deployment
---
# Deploy families (Python-first)

How product repos choose a **consistent** CI/CD path on this platform without inventing one-off pipelines.

Related:

- Image lifecycle and service profiles: [qa-image-lifecycle.md](qa-image-lifecycle.md)
- Workflow library catalog: [../reusable-workflows.md](../reusable-workflows.md)

**Out of this document’s Python wave:** Keepsake / Foreman **DualApp** (`deploy-qa-app-dual`) stays as documented in the lifecycle doc. Rust/binder and Java (pdp) are not covered here.

---

## Decision tree

```text
Python product repo?
  │
  ├─ Ships a container + Helm chart in dpk-infra?
  │     → Profile: Service  →  deploy-qa.yml@master
  │
  ├─ Ships a wheel to private PyPI (library / shared package)?
  │     → Profile: Library  →  test-build-publish-python-package.yml@master
  │
  ├─ Dual-artifact (image + wheel)?  e.g. keepsake-image-sd
  │     → Both callers are OK (Service + Library)
  │
  ├─ Playwright / special e2e matrix / non–app-single image?
  │     → Exception (custom workflow). Do not force deploy-qa.
  │
  └─ Keepsake or Foreman app stack (backend+frontend blue/green)?
        → DualApp  →  deploy-qa-app-dual.yml@master  (out of Python wave)
```

Local `make b` remains the engineer loop for many repos. Passing `make b` does **not** prove GitHub Actions will pass: orchestrators run their own `uv` / Docker / Helm steps.

---

## Profile: Library

| | |
|--|--|
| **Reusable** | `.github/workflows/test-build-publish-python-package.yml` |
| **Artifact** | Wheel → QA private PyPI |
| **Typical members** | `audio_ai`, `text_ai`, `video_ai`, `image_ai`, `binder-sdk`, `binder-client` (PyPI `dpk-client`) |
| **Not ready yet** | `keepsake-resume` (no GitHub remote / no workflows) |

### Adoption checklist (Library)

- [ ] GitHub repo exists with Actions enabled
- [ ] Secrets: `PRIVATE_PYPI_URL`, `PRIVATE_PYPI_USERNAME`, `PRIVATE_PYPI_PASSWORD`
- [ ] Package + tests layout compatible with the reusable (`test_paths`, coverage package name)
- [ ] Thin consumer workflow (`uses:` + `secrets: inherit` or explicit PyPI secrets)
- [ ] README CI badge pointing at the consumer workflow

### Thin caller sketch

```yaml
jobs:
  ci:
    uses: dpkimball/dpk-ci/.github/workflows/test-build-publish-python-package.yml@master
    with:
      package_name: my-package
      coverage_package_name: my_package
      test_paths: tests
      run_lint: true
    secrets: inherit   # or map PRIVATE_PYPI_* explicitly
```

Prefer the path-filter + “CI validate” gate pattern used by `keepsake-services` when branch protection must always see a check.

---

## Profile: Service

| | |
|--|--|
| **Reusable** | `.github/workflows/deploy-qa.yml` |
| **Artifact** | Docker image → local registry → (usually) GHCR + `dpk-infra` Helm PR |
| **Typical members (live)** | `image-decipher`, `text-decipher`, `video-decipher`, `resume-pipeline`, `dpk-agent`, `keepsake-image-sd` |
| **Pilot / migrate** | `keepsake-media` (pilot); then `app-registry`, `workspace-host` after infra prep |

### Service profile forks (not “one identical recipe”)

These are intentional inputs on the same orchestrator:

| Input | Common values | Effect |
|-------|---------------|--------|
| `service_profile` | `decipher` \| `app-single` (`brain` = alias) | Which registry Helm points at; whether promote blocks Helm |
| `promote_to_ghcr` | `true` (default) \| `false` | e.g. resume-pipeline may skip promote |
| `python_version` | `3.10` / `3.11` / `3.12` | Matches the image/runtime |
| `helm_chart_path` | `charts/.../values-qa.yaml` | Empty = no Helm PR |

See [qa-image-lifecycle.md](qa-image-lifecycle.md) for registry rules per profile.

### Hard contract (easy to miss)

`deploy-qa` will not start or will fail unless:

1. **Secrets (required):** `PRIVATE_PYPI_*`, `PAT_WORKFLOWGITACTION`, `PAT_INFRA_PR`
2. **Install shape:** `uv sync --dev --extra develop` then `uv run pytest ${test_dir}` — repos without a usable `develop` extra leave pytest missing
3. **Dockerfile** under `working_dir`
4. **Helm:** usually `dpk-infra/charts/<app>/values-qa.yaml` + QA Argo Application when Helm is required
5. Job permissions on the consumer `uses` job: `contents: read`, `packages: write`, `pull-requests: write`

### Adoption checklist (Service)

- [ ] Secrets above present on the GitHub repo
- [ ] `develop` extra (or equivalent) so deploy-qa’s `uv sync` installs test deps
- [ ] `tests/` (or explicit `test_dir`) green under that install
- [ ] Dockerfile under `working_dir`
- [ ] `values-qa.yaml` in dpk-infra + QA Argo app (if Helm required)
- [ ] Thin caller → `deploy-qa.yml@master` with `service_profile`, `helm_chart_path`, `secrets: inherit`
- [ ] README CI badge
- [ ] No hand-rolled “GHCR push + yq + dpk-infra PR” in the consumer

### Thin caller sketch

```yaml
jobs:
  ci:
    permissions:
      contents: read
      packages: write
      pull-requests: write
    uses: dpkimball/dpk-ci/.github/workflows/deploy-qa.yml@master
    with:
      project_name: my-service
      image_name: my-service
      working_dir: .
      test_dir: tests/
      helm_chart_path: charts/my-service/values-qa.yaml
      service_profile: app-single   # or decipher
    secrets: inherit
```

Nested `uses` inside `deploy-qa` must keep FQCN `@master` paths (not `./`). Relative paths resolve in the **caller** repo and cause `startup_failure`.

---

## Profile: DualApp (out of Python wave)

| | |
|--|--|
| **Reusable** | `deploy-qa-app-dual.yml` |
| **Members** | `keepsake`, `foreman` (and related app-stack callers) |

Product PR suites (e2e, playwright, lint matrices) stay repo-local. Only **deploy** is shared. Do not fold DualApp into Service.

---

## Explicit NO list (do not force-fit)

| Repo / case | Why |
|-------------|-----|
| **keepsake-e2e-tests** | Playwright, marker-filtered tests, GHCR-direct, Helm `values.yaml` (not values-qa). Needs a dedicated e2e reusable or stays custom. |
| **repo-dashboard via dpk-workspace umbrella** | Missing deploy secrets on the umbrella, `uv.lock` gitignored, no values-qa, extras gap. Keep thin path-filtered CI until checklist or extract to its own repo. |
| **keepsake-resume** | No GitHub remote / workflows yet. Create repo first, then Library profile. |
| **pdp** | Java + Python snowflake; not on these Python orchestrators. |

### Security audit (orchestration in dpk-ci)

| | |
|--|--|
| **Reusable** | `security-audit-dispatch.yml` |
| **Platform** | `dpkimball/security-audit` (`audit-on-request.yml` on isolated runners) |
| **Consumer** | Thin `.github/workflows/security-audit.yml` with `uses:` + `repository_name` / `classification` |

Do **not** paste the old ~170-line dispatch/wait script into app repos. Do **not** `workflow_call` the scan implementation from the caller (runner labels). Changes to polling/timeouts/logging land once in dpk-ci.

---

## Membership snapshot (Python wave)

| Profile | On platform | Migrating / pilot | Blocked / exception |
|---------|-------------|-------------------|---------------------|
| Library | AI libs, binder-sdk, binder-client | keepsake-resume (after remote) | — |
| Service | decipher ×3, resume-pipeline, dpk-agent, keepsake-image-sd | keepsake-media → app-registry, workspace-host | umbrella repo-dashboard, e2e-tests |
| DualApp | keepsake, foreman | — | — |

Tracking issues (work one at a time):

- Doctrine: this doc (`dpk-ci#187`)
- PR Checks family labels: `dpk-workspace#64`
- Media pilot: `keepsake-media#12`
- Infra values-qa/Argo: `dpk-infra#563`
- Callers: `app-registry#6`, `workspace-host#8`
- Umbrella / e2e docs: `dpk-workspace#65`, `keepsake-e2e-tests#52`

---

## Anti-patterns

- New hand-rolled “build + push GHCR + open dpk-infra PR” in a Python service that could call `deploy-qa`
- New lint-only `ci.yml` as the **destination** for a product Service/Library that should be on these orchestrators
- Claiming “on template” without the adoption checklist
- Calling `deploy-qa` with relative nested workflow paths
- Pointing Helm at the wrong profile registry (decipher vs app-single)
