# Reusable Workflows Documentation

## Workflow Library (spec 0040)

Workflows are organized in three tiers. Consumers call tier-2 orchestrators only.

| Tier | Role | Files |
|------|------|-------|
| 1 — Atomic helpers | Single-responsibility steps; not called by consumers | `promote-local-to-ghcr.yml`, `update-helm-values-qa.yml` |
| 2 — Orchestrators | Compose tier-1 helpers; consumers call these | `deploy-qa.yml` *(canonical)*, `test-and-build-ai.yml` *(alias — `deploy_qa_v2: false` default)*, `test-build-publish-python-package.yml`, `build-qa-images-blue-green.yml` *(legacy — P5)* |
| 3 — Consumer workflows | Thin `workflow_call` + project-specific inputs | each app's `ci.yml` |

```
consumer ci.yml
    └── deploy-qa.yml  (tier 2, orchestrator — P2+)
            ├── promote-local-to-ghcr.yml  (tier 1)
            └── update-helm-values-qa.yml  (tier 1)
```

See `docs/deployment/qa-image-lifecycle.md` for the end-to-end QA image lifecycle.

---

## Overview

The `keepsake-images` repository provides comprehensive reusable GitHub Actions workflows that all Keepsake repos can use via `workflow_call`. These workflows combine multiple steps (test, build, publish) into single reusable workflows, eliminating duplication and ensuring consistent CI/CD patterns across the ecosystem.

## Available Workflows

### 1. `test-build-publish-python-package.yml`

**Comprehensive workflow** for Python packages that combines testing, building, and publishing in one reusable workflow. Perfect for `dpk-client`, `keepsake-services`, and other Python packages.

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
    uses: dpkimball/keepsake-images/.github/workflows/test-build-publish-python-package.yml@master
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

### 3. `test-and-build-ai.yml` *(alias — existing callers; `deploy_qa_v2: false` default)*

> Thin alias for `deploy-qa.yml`. Existing callers continue working unchanged. The `deploy_qa_v2` default flips to `true` in the P3 release window (paired with keepsake-brain migration).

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
    uses: dpkimball/keepsake-images/.github/workflows/test-and-build-ai.yml@master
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
- `helm_chart_path` (optional): Path to Helm values file in keepsake-infra. If set, creates an infra PR on master push.
- `deploy_qa_v2` (optional, default `false`): Enable v2 promote + extracted Helm (spec 0040). Set `true` to opt in.
- `service_profile` (optional): `decipher` | `brain` | `app-single`. Auto-detected when empty.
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

### Python Package Example (dpk-client)

```yaml
name: DPK Client - Test and Build

on:
  push:
    branches: [master]
  pull_request:
    types: [opened, synchronize, reopened]

jobs:
  ci:
    uses: dpkimball/keepsake-images/.github/workflows/test-build-publish-python-package.yml@master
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
    uses: dpkimball/keepsake-images/.github/workflows/test-and-build-ai.yml@master
    with:
      project_name: image-ai
      image_name: keepsake-image-ai
      working_dir: ./labs/keepsake-ai/image_ai
      test_dir: keepsake_image_ai/tests
    secrets: inherit
```

---

### 3. `build-qa-images-blue-green.yml`

**Comprehensive workflow** for building Docker images with blue/green deployment support. Creates images tagged for QA environments: `qa-blue`, `qa-green`, `qa-latest`. Used by `keepsake`, `dpk-dashboard`, and other services that need blue/green deployments.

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
    uses: dpkimball/keepsake-images/.github/workflows/build-qa-images-blue-green.yml@master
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
    uses: dpkimball/keepsake-images/.github/workflows/build-qa-images-blue-green.yml@master
    with:
      backend_image_name: dpk-dashboard-backend
      frontend_image_name: dpk-dashboard-frontend
      backend_context: ./dashboard
      frontend_context: ./frontend
      environment: both
    secrets: inherit
```

---

### 4. `create-infra-pr.yml`

**Reusable workflow** for creating PRs in `keepsake-infra` to update Helm values files. Used by PR workflows (like `keepsake` PR CI) and can replace direct commit approaches (like `dpk`).

**Usage:**
```yaml
jobs:
  infra-pr:
    needs: e2e
    if: success()
    uses: dpkimball/keepsake-images/.github/workflows/create-infra-pr.yml@master
    with:
      backend_image_tag: pr-123-abc1234
      frontend_image_tag: pr-123-abc1234
      backend_image_repo: ghcr.io/dpkimball/keepsake-backend
      frontend_image_repo: ghcr.io/dpkimball/keepsake-frontend
      backend_chart_path: charts/keepsake-backend/values-qa.yaml
      frontend_chart_path: charts/keepsake-frontend/values-qa.yaml
      prestart_chart_path: charts/keepsake-prestart/values-qa.yaml
      pr_title: "QA: bump backend/frontend to pr-123-abc1234 (PR #123)"
      pr_branch: chore/qa-bump-123-abc1234
      pr_labels: qa,automation
      source_pr_number: "123"
      source_sha: abc1234
    secrets:
      PAT_WORKFLOWGITACTION: ${{ secrets.PAT_WORKFLOWGITACTION }}
```

**Inputs:**
- `backend_image_tag` (required): Backend image tag
- `frontend_image_tag` (required): Frontend image tag
- `prestart_image_tag` (optional): Prestart image tag (defaults to backend tag)
- `backend_image_repo` (required): Backend image repository
- `frontend_image_repo` (required): Frontend image repository
- `backend_chart_path` (required): Path to backend Helm values file
- `frontend_chart_path` (required): Path to frontend Helm values file
- `prestart_chart_path` (optional): Path to prestart Helm values file
- `pr_title` (required): PR title
- `pr_body` (optional): PR body (auto-generated if not provided)
- `pr_branch` (required): Branch name for the PR
- `pr_labels` (optional): Comma-separated PR labels (default: `qa,automation`)
- `commit_message` (optional): Commit message (auto-generated if not provided)
- `source_pr_number` (optional): Source PR number (for PR workflows)
- `source_sha` (optional): Source commit SHA
- `source_repo` (optional): Source repository (default: `github.repository`)

**Features:**
- Automatically updates Helm values files with new image tags
- Supports multiple chart formats (tag on same line or separate lines)
- Auto-generates PR body and commit message if not provided
- Validates PAT token before attempting operations
- Creates PRs in `keepsake-infra` repository

**Secrets:**
- `PAT_WORKFLOWGITACTION` (required): GitHub token for creating PRs

**Example for dpk (replacing direct commit):**
```yaml
jobs:
  update-helm-values:
    needs: build-and-push
    uses: dpkimball/keepsake-images/.github/workflows/create-infra-pr.yml@master
    with:
      backend_image_tag: sha-${{ needs.build-and-push.outputs.short }}
      frontend_image_tag: sha-${{ needs.build-and-push.outputs.short }}
      backend_image_repo: ghcr.io/dpkimball/dpk
      frontend_image_repo: ghcr.io/dpkimball/dpk
      backend_chart_path: charts/dpk/values-qa.yaml
      frontend_chart_path: charts/dpk/values-qa.yaml
      pr_title: "🤖 QA: Update dpk image to sha-${{ needs.build-and-push.outputs.short }}"
      pr_branch: ci/dpk-update-${{ needs.build-and-push.outputs.short }}
      source_sha: ${{ github.sha }}
    secrets:
      PAT_WORKFLOWGITACTION: ${{ secrets.PAT_WORKFLOWGITACTION }}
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

Updates `.image.repository`, `.image.tag`, `.image.pullPolicy` in a keepsake-infra Helm values file and opens a PR via `peter-evans/create-pull-request@v6`. P1 scope: `helm_scope: single-image`. P5 will add `app-stack` (multi-chart) and absorb `update-qa-on-merge.yml` / `create-infra-pr.yml`.

**Inputs:** `helm_chart_path` (required), `image_repository` (required), `image_tag` (required), `service_name` (required), `runner`

---

## Future Workflows

Additional reusable workflows planned:
- `deploy-k8s.yml` - Deploy to Kubernetes using Helm
- `security-scan.yml` - Scan images for vulnerabilities
