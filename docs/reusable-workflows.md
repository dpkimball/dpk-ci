---
title: Reusable Workflows Documentation
description: Catalog and usage guide for all dpk-ci reusable GitHub Actions workflows.
category: development
---
# Reusable Workflows Documentation

## Workflow Library (spec 0040)

Workflows are organized in three tiers. Consumers call tier-2 orchestrators only.

| Tier | Role | Files |
|------|------|-------|
| 1 — Atomic helpers | Single-responsibility steps; not called by consumers for Helm | `promote-local-to-ghcr.yml`, `update-helm-values-qa.yml`, `build-qa-images-blue-green.yml` *(dual-image build only)* |
| 2 — Orchestrators | Compose tier-1 helpers; consumers call these | `deploy-qa.yml` *(canonical)*, `deploy-qa-app-dual.yml` *(app stacks)*, `test-and-build-ai.yml` *(alias — `deploy_qa_v2: false` default)*, `test-build-publish-python-package.yml`, `security-audit-dispatch.yml` *(dispatch+wait to security-audit)* |
| 3 — Consumer workflows | Thin `workflow_call` + project-specific inputs | each app's `ci.yml`, each app's `security-audit.yml` |

```text
consumer ci.yml / update-qa-on-merge*.yml
    └── deploy-qa.yml  (tier 2 — single image)
            ├── promote-local-to-ghcr.yml  (tier 1)
            └── update-helm-values-qa.yml  (tier 1, helm_scope: single-image)

consumer update-qa-on-merge*.yml
    └── deploy-qa-app-dual.yml  (tier 2 — backend + frontend)
            ├── build-qa-images-blue-green.yml  (tier 1, unless skip_build)
            └── update-helm-values-qa.yml  (tier 1, helm_scope: app-stack)
```

See `docs/deployment/qa-image-lifecycle.md` for the end-to-end QA image lifecycle.
See `docs/deployment/deploy-families.md` for Python Library vs Service choice and adoption checklists.

---

## Runner policy (non-negotiable)

**Never** use GitHub-hosted runners (`ubuntu-latest`, `windows-latest`, `macos-latest`, or versioned `ubuntu-*` / `windows-*` / `macos-*` images). **Always** self-hosted labels: `self-hosted`, `product-ci`, `product-ci-linux`, `product-ci-macos`, `product-ci-windows`, `ci-wait`.

Hosted jobs do not start when org billing/spending limits block GitHub-hosted minutes. The caller workflow can then `startup_failure` with zero jobs, and required checks stay on **Expected — Waiting for status to be reported**.

## Overview

The `dpk-ci` repository provides comprehensive reusable GitHub Actions workflows that all Keepsake repos can use via `workflow_call`. These workflows combine multiple steps (test, build, publish) into single reusable workflows, eliminating duplication and ensuring consistent CI/CD patterns across the ecosystem.

## Available Workflows

### 1. `test-build-publish-python-package.yml`

**Comprehensive workflow** for Python packages that combines testing, building, and publishing in one reusable workflow. Perfect for `binder-client` (PyPI package `dpk-client`), `binder-sdk`, and other Python packages.

**Usage:**
```yaml
name: Test and Build

on:
  push:
    branches: [main, master, develop]
  pull_request:
    branches: [main, master, develop]

jobs:
  ci:
    uses: dpkimball/dpk-ci/.github/workflows/test-build-publish-python-package.yml@master
    with:
      package_name: dpk-client
      coverage_package_name: dpk_client
      test_paths: tests
      python_versions: '["3.10", "3.11", "3.12"]'
      python_version: "3.11"
      run_lint: true
      lint_command: ruff check . --exclude 'dpk_client/*_pb2.py'
      coverage: true
    secrets:
      PRIVATE_PYPI_URL: ${{ secrets.PRIVATE_PYPI_URL }}
      PRIVATE_PYPI_USERNAME: ${{ secrets.PRIVATE_PYPI_USERNAME }}
      PRIVATE_PYPI_PASSWORD: ${{ secrets.PRIVATE_PYPI_PASSWORD }}
```

**Inputs:**
- `package_name` (required): Name of the package (e.g., `dpk-client`, `keepsake-services`)
- `coverage_package_name` (optional): Package name for coverage (defaults to `package_name`)
- `working_directory` (optional): Working directory path (default: `.`)
- `test_paths` (optional): Test paths for pytest (default: `tests/`)
- `python_version` (optional): Python version for build (default: `3.11`)
- `python_versions` (optional): JSON array of Python versions for matrix testing (default: `["3.10", "3.11", "3.12"]`)
- `test_args` (optional): Additional pytest arguments
- `coverage` (optional): Generate coverage report (default: `true`)
- `run_lint` (optional): Run linting job (default: `false`)
- `run_test` (optional): Run test job (default: `true`)
- `lint_command` (optional): Lint command (default: `ruff check .`)
- `pypi_url` (optional): Private PyPI URL (can also use secrets)
- `pypi_username` (optional): Private PyPI username (can also use secrets)
- `pypi_password` (optional): Private PyPI password (can also use secrets)
- `test_runner` (optional): Runner for test job (default: `self-hosted`)
- `build_runner` (optional): Runner for build job (default: `ubuntu-latest`)
- `publish_runner` (optional): Runner for publish job (default: `self-hosted`)
- `lint_runner` (optional): Runner for lint job (default: `ubuntu-latest`)
- `wheel_artifact_name` (optional): Wheel artifact name (default: `python-wheel`)
- `sdist_artifact_name` (optional): Sdist artifact name (default: `python-sdist`)
- `build_wheel_only` (optional): Build wheel only, not sdist (default: `false`)

**Jobs:**
- `lint`: Runs linting (if `run_lint: true`)
- `test`: Runs tests with matrix Python versions, generates coverage, uploads to Codecov
- `build`: Builds wheel and sdist (only on push to main/master)
- `publish-private`: Publishes to private PyPI (only on push to main/master)

**Secrets:**
- `PRIVATE_PYPI_URL` (optional): Private PyPI URL
- `PRIVATE_PYPI_USERNAME` (optional): Private PyPI username
- `PRIVATE_PYPI_PASSWORD` (optional): Private PyPI password

**Benefits:**
- Single workflow call replaces entire test/build/publish pipeline
- Matrix testing across multiple Python versions
- Automatic coverage generation and Codecov upload
- Conditional execution (skip tests on merge to master if already verified in PR)
- Supports both linting and testing in one workflow

---

### 2. `deploy-qa.yml` *(canonical — use this for new consumers)*

Canonical QA orchestrator. `deploy_qa_v2: true` by default. New consumers should call this directly. See usage example under `test-and-build-ai.yml`; replace `test-and-build-ai.yml` with `deploy-qa.yml` and drop `deploy_qa_v2`.

---

### 2b. `deploy-qa-app-dual.yml` *(app stacks — foreman, keepsake, dpk-dashboard)*

Tier-2 orchestrator for backend + frontend QA apps. Composes `build-qa-images-blue-green` (unless `skip_build: true`) + `update-helm-values-qa` with `helm_scope: app-stack`.

**Usage (merge deploy — foreman / keepsake):**
```yaml
jobs:
  deploy-qa:
    uses: dpkimball/dpk-ci/.github/workflows/deploy-qa-app-dual.yml@master
    with:
      stack_name: keepsake
      backend_image_name: keepsake-backend
      frontend_image_name: keepsake-frontend
      backend_chart_path: charts/keepsake-backend/values-qa.yaml
      frontend_chart_path: charts/keepsake-frontend/values-qa.yaml
      prestart_chart_path: charts/keepsake-prestart/values-qa.yaml
    secrets:
      PAT_WORKFLOWGITACTION: ${{ secrets.PAT_WORKFLOWGITACTION }}
```

**Usage (Helm-only — dpk-dashboard, images built on PR):**
```yaml
    with:
      stack_name: dpk-dashboard
      skip_build: true
      image_tag: qa-blue-abc1234
      branch_slug: abc1234
      # ... chart paths and image names
```

---

### 3. `test-and-build-ai.yml` *(alias — existing callers; `deploy_qa_v2: false` default)*

> Thin alias for `deploy-qa.yml`. Existing callers continue working unchanged. The `deploy_qa_v2` default flips to `true` in the P3 release window (paired with dpk-agent migration).

**Comprehensive workflow** for AI modules that combines testing and Docker image building. Used by `image-ai`, `audio-ai`, `video-ai`, `text-ai`, and other AI modules.

**Usage:**
```yaml
name: Test and Build AI

on:
  push:
    branches: [master]
  pull_request:
    types: [opened, synchronize, reopened]

jobs:
  ci:
    uses: dpkimball/dpk-ci/.github/workflows/test-and-build-ai.yml@master
    with:
      project_name: image-ai
      image_name: keepsake-image-ai
      working_dir: ./labs/keepsake-ai/image_ai
      test_dir: keepsake_image_ai/tests
    secrets: inherit
```

**Inputs:**
- `project_name` (required): Name of the project (e.g., `image-ai`, `text-ai`)
- `image_name` (required): Name of the Docker image (e.g., `keepsake-image-ai`)
- `working_dir` (required): Working directory path (e.g., `./labs/keepsake-ai/image_ai`)
- `test_dir` (required): Test directory path (e.g., `keepsake_image_ai/tests`)
- `python_version` (optional): Python version (default: `3.10`)
- `docker_registry` (optional): Docker registry (default: `ghcr.io`)
- `runner` (optional): Runner type (default: `self-hosted`)
- `setup_test_dependencies_action` (optional): Path to custom setup action for test dependencies (e.g., `./.github/actions/setup-test-dependencies`)
- `helm_chart_path` (optional): Path to Helm values file in dpk-infra. If set, creates an infra PR on master push.
- `deploy_qa_v2` (optional, default `false`): Enable v2 promote + extracted Helm (spec 0040). Set `true` to opt in.
- `service_profile` (optional): `decipher` | `app-single`; `brain` remains a backward-compatible alias for `app-single`. When empty, `image_name: dpk-agent` auto-detects as `app-single`.
- `promote_to_ghcr` (optional, default `true`): Push sha + mutable tags to GHCR on master push (v2 only).
- `ghcr_image_name` (optional): Override GHCR package name when it differs from `image_name` (v2 only).

**Jobs:**
- `test`: Runs tests with pytest, generates coverage
- `build`: Builds Docker image with base image support, pushes to GHCR with PR tags

**Features:**
- Optimized PR image reuse on merge to master (reuses tested PR images instead of rebuilding)
- Automatic PR tagging (`pr-{number}-{short_sha}`)
- Base image detection and SHA tagging for reproducible builds
- Custom test dependency setup support via delegate pattern

**Secrets:**
- `PRIVATE_PYPI_URL` (required): Private PyPI URL
- `PRIVATE_PYPI_USERNAME` (required): Private PyPI username
- `PRIVATE_PYPI_PASSWORD` (required): Private PyPI password
- `PAT_WORKFLOWGITACTION` (required): GitHub token for pushing to GHCR
- `GITHUB_TOKEN`: Automatically provided (for GitHub API access)

---

## Benefits of Comprehensive Workflows

1. **Simplicity**: Single workflow call replaces multiple workflow calls
2. **Consistency**: All repos use the same test/build/publish logic
3. **Maintainability**: Fix bugs or add features in one place
4. **Standardization**: Ensures all packages follow the same patterns
5. **Reduced Duplication**: No need to copy/paste workflow code
6. **Optimization**: Built-in optimizations like PR image reuse, conditional execution
7. **Versioning**: Can pin to specific versions or use `@master` for latest

---

## Examples

### Python Package Example (binder-client)

```yaml
name: Binder Client - Test and Build

on:
  push:
    branches: [master]
  pull_request:
    types: [opened, synchronize, reopened]

jobs:
  ci:
    uses: dpkimball/dpk-ci/.github/workflows/test-build-publish-python-package.yml@master
    with:
      package_name: dpk-client
      coverage_package_name: dpk_client
      test_paths: tests
      python_versions: '["3.10", "3.11", "3.12"]'
      python_version: "3.11"
      run_lint: ${{ github.event_name != 'push' || github.ref != 'refs/heads/master' }}
      run_test: ${{ github.event_name != 'push' || github.ref != 'refs/heads/master' }}
      lint_command: ruff check . --exclude 'dpk_client/*_pb2.py'
      coverage: true
    secrets: inherit
```

### AI Module Example (image-ai)

```yaml
name: Image AI - Test and Build

on:
  push:
    branches: [master]
  pull_request:
    types: [opened, synchronize, reopened]

jobs:
  ci:
    uses: dpkimball/dpk-ci/.github/workflows/test-and-build-ai.yml@master
    with:
      project_name: image-ai
      image_name: keepsake-image-ai
      working_dir: ./labs/keepsake-ai/image_ai
      test_dir: keepsake_image_ai/tests
    secrets: inherit
```

---

### 4. `build-qa-images-blue-green.yml` *(tier 1 — dual-image build; do not use for Helm)*

**Tier-1 build helper** for backend + frontend QA images with blue/green tags (`qa-blue-{sha}`, etc.). Prefer calling via `deploy-qa-app-dual.yml` on merge; PR workflows may call directly through `_build-qa-images.yml`.

**Usage:**
```yaml
name: Build QA Images

on:
  workflow_dispatch:
    inputs:
      environment:
        description: 'QA Environment (blue, green, or both)'
        required: true
        default: 'blue'
        type: choice
        options:
          - blue
          - green
          - both

jobs:
  build-qa-images:
    uses: dpkimball/dpk-ci/.github/workflows/build-qa-images-blue-green.yml@master
    with:
      backend_image_name: keepsake-backend
      frontend_image_name: keepsake-frontend
      backend_context: ./backend
      frontend_context: ./frontend
      environment: ${{ inputs.environment || 'blue' }}
      registry: ghcr.io
      runner: self-hosted
    secrets:
      PAT_WORKFLOWGITACTION: ${{ secrets.PAT_WORKFLOWGITACTION }}
      PRIVATE_PYPI_URL: ${{ secrets.PRIVATE_PYPI_URL }}
      PRIVATE_PYPI_USERNAME: ${{ secrets.PRIVATE_PYPI_USERNAME }}
      PRIVATE_PYPI_PASSWORD: ${{ secrets.PRIVATE_PYPI_PASSWORD }}
```

**Inputs:**
- `backend_image_name` (required): Backend image name (e.g., `keepsake-backend`, `dpk-dashboard-backend`)
- `frontend_image_name` (required): Frontend image name (e.g., `keepsake-frontend`, `dpk-dashboard-frontend`)
- `backend_context` (optional): Backend build context path (default: `./backend`)
- `frontend_context` (optional): Frontend build context path (default: `./frontend`)
- `environment` (optional): QA Environment - `blue`, `green`, or `both` (default: `blue`)
- `tag_suffix` (optional): Additional tag suffix (default: `''`)
- `registry` (optional): Docker registry (default: `ghcr.io`)
- `registry_owner` (optional): Registry owner/namespace (default: `github.repository_owner`)
- `runner` (optional): Runner type (default: `self-hosted`)

**Outputs:**
- `backend_tags`: Comma-separated list of backend image tags
- `frontend_tags`: Comma-separated list of frontend image tags
- `short`: Short commit SHA (7 characters)
- `environment`: Environment that was built (`blue`, `green`, or `both`)

**Tags Created:**
- `qa-blue`, `qa-blue-{sha}`, `qa-blue-{timestamp}`
- `qa-green`, `qa-green-{sha}`, `qa-green-{timestamp}` (if green or both)
- `qa-latest`, `qa-latest-{sha}` (always created)

**Secrets:**
- `PAT_WORKFLOWGITACTION` (required): GitHub token for pushing to GHCR
- `PRIVATE_PYPI_URL` (optional): Private PyPI URL
- `PRIVATE_PYPI_USERNAME` (optional): Private PyPI username
- `PRIVATE_PYPI_PASSWORD` (optional): Private PyPI password

**Features:**
- Blue/green deployment support with environment-specific tags
- Automatic timestamp and SHA tagging for traceability
- Supports building for blue, green, or both environments
- Configurable build contexts for different project structures
- PyPI configuration for private dependencies

**Example for dpk-dashboard:**
```yaml
jobs:
  build-qa-images:
    uses: dpkimball/dpk-ci/.github/workflows/build-qa-images-blue-green.yml@master
    with:
      backend_image_name: dpk-dashboard-backend
      frontend_image_name: dpk-dashboard-frontend
      backend_context: ./dashboard
      frontend_context: ./frontend
      environment: both
    secrets: inherit
```

---

## Contributing

When adding new reusable workflows:

1. Create workflow in `.github/workflows/`
2. Document inputs, outputs, and usage in this file
3. Add examples
4. Update requirements-gathering.md if needed
5. Test with at least one consuming repo

---

---

### Tier-1 helpers (do not call from consumer repos)

#### `promote-local-to-ghcr.yml`

Pulls a local-registry image by SHA tag, pushes the required `sha-{short_sha}` tag to GHCR (hard fail on error), then pushes mutable `latest` + branch tags with `continue-on-error`. Called by orchestrators only.

**Inputs:** `image_name` (required), `short_sha` (required), `local_registry`, `ghcr_repository`, `promote_tag`, `push_mutable_tags`, `runner`

**Outputs:** `ghcr_tag`, `promote_succeeded`

#### `update-helm-values-qa.yml`

Updates Helm values in dpk-infra and opens a PR via `peter-evans/create-pull-request@v6`. Supports `helm_scope: single-image` (decipher, brain) and `helm_scope: app-stack` (foreman, keepsake, dpk-dashboard via `deploy-qa-app-dual`).

**Inputs:** `helm_chart_path` (required), `image_repository` (required), `image_tag` (required), `service_name` (required), `runner`

#### `security-audit-dispatch.yml`

Orchestrates PR/default-branch security audits via the Security Audit HTTP API
(`POST /v1/audits`). The scan runs on isolated security-audit workers, not on
the caller.

**Disjoint runner pools (required):**

| Job | `runs-on` | Pool |
|-----|-----------|------|
| Wait for CI | `ci-wait` | Orchestration only — must not be eligible for product CI |
| Thin audit HTTP client | `inputs.runner` (default `product-ci`) | Must not share eligibility with Wait (`ci-wait`) |
| Product CI (consumer workflows) | `product-ci` | Must not be eligible for Wait |

Prefer **runner groups + labels** where available: labels select workload
purpose; runner groups constrain repository access and pool membership.

Every consumer that calls this workflow must have at least one online runner
with the `ci-wait` label before Wait can schedule. See dpk-ci#211.

**Consumer:**
```yaml
jobs:
  security-audit:
    uses: dpkimball/dpk-ci/.github/workflows/security-audit-dispatch.yml@master
    with:
      repository_name: binder
      classification: high
      # optional: runner: product-ci
    secrets: inherit
```

**Inputs:** `repository_name` (required), `classification` (default `high`), `github_repository` (optional; defaults to caller), `runner` (thin client only; default `product-ci`)

Fleet ALIGNED pattern: `codev/specs/security-audit-consumer-alignment.md` (#218).

**Secrets:** `SECURITY_AUDIT_API_KEY` (and optional `PAT_WORKFLOWGITACTION`) via `secrets: inherit`

---

### Binder desktop CI / release

#### `binder-ci.yml`

Full workspace CI on self-hosted `product-ci-linux`: `cargo fmt --check`, `CI=true make b`, plugin boundary-check. Consumer: `binder/.github/workflows/ci.yml`.

#### `binder-ci-matrix.yml`

Multi-OS `binder-app` build/test (`fail-fast: false`). Does **not** produce installers. Call alongside `binder-ci.yml`.

| Cell | Runner | Target |
|------|--------|--------|
| macos-aarch64 | `product-ci-macos` (DPK-Studio) | `aarch64-apple-darwin` |
| windows-x86_64 | `product-ci-windows` (self-hosted Windows) | `x86_64-pc-windows-msvc` |
| linux-x86_64 | `product-ci-linux` (QA) | `x86_64-unknown-linux-gnu` |

Does **not** produce installers. Call alongside `binder-ci.yml`. Require both checks in branch protection.

```yaml
jobs:
  ci:
    uses: dpkimball/dpk-ci/.github/workflows/binder-ci.yml@master
    secrets: inherit
  ci-matrix:
    uses: dpkimball/dpk-ci/.github/workflows/binder-ci-matrix.yml@master
    secrets: inherit
```

#### `binder-desktop-release.yml`

Tag / `workflow_dispatch` packaging: DMG + portable Windows `.exe` + AppImage, smoke (start → healthy → CI kill), then draft→publish Release with `SHA256SUMS` + `build-manifest.json`.

**Required input:** `dpk_ci_sha` — git SHA of the dpk-ci revision that contains the workflow file being executed (must match the `@sha` / pin used in `uses:`).

```yaml
jobs:
  release:
    uses: dpkimball/dpk-ci/.github/workflows/binder-desktop-release.yml@master
    with:
      dpk_ci_sha: "<same commit as uses pin, or master tip when @master>"
    secrets: inherit
```

See `codev/specs/binder-desktop-release-ci.md` and issue #224.

---

### `build-rust-binary-image.yml`

Reusable workflow that builds a Rust binary Docker image and, on non-PR events, pushes `ghcr.io/{owner}/{image}:latest` and `:{sha}`.

```yaml
jobs:
  docker:
    uses: dpkimball/dpk-ci/.github/workflows/build-rust-binary-image.yml@master
    with:
      project_name: app-registry
      image_name: app-registry
      runner: product-ci
    secrets: inherit
```

**Secrets:**
- `PAT_WORKFLOWGITACTION` (required for GHCR push): package-owner PAT. Login uses `username: github.repository_owner`, matching `deploy-qa.yml` and `promote-local-to-ghcr.yml`. Falls back to `github.token` only when the PAT is unset.
- `PRIVATE_CARGO_URL` (required when `needs_kellnr: true`)

Callers must grant `packages: write` and pass `secrets: inherit` (or pass `PAT_WORKFLOWGITACTION` explicitly).

---

### Architecture regression

Tier-2 reusable workflow: `.github/workflows/architecture-regression.yml`.

Checks out the caller with full history, builds the pinned trusted CodeIntel analyzer `ca70f55a71f469f1a8a270673b920c78f1b1a1d0` with the same bindb pin as CodeIntel CI (`40730ea18571f2e1ba8cc9e9c7be635a33351a37`), and invokes the composite action. Callers cannot select the analyzer revision. Default mode is `report`. `enforce` uses the trusted analyzer only. Baseline restore uses the fresh default-branch tip key. Only a successful promotion is saved.

The reusable job skips fork `pull_request` events before `product-ci` is scheduled. Callers must use the same gate.

```yaml
jobs:
  architecture-regression:
    if: github.event_name != 'pull_request' || github.event.pull_request.head.repo.full_name == github.repository
    uses: dpkimball/dpk-ci/.github/workflows/architecture-regression.yml@master
    with:
      name: foreman
      mode: report
```

Inputs:

- `name` (required): repository name recorded in the report
- `mode`: `report` or `enforce` (default `report`)
- `peers`: newline-separated `name=path` peer checkouts

## Future Workflows

Additional reusable workflows planned:
- `deploy-k8s.yml` - Deploy to Kubernetes using Helm
