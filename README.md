# DPK CI (base images & reusable workflows)

GitHub repository: [`dpkimball/dpk-ci`](https://github.com/dpkimball/dpk-ci) (renamed from `keepsake-images`; old URLs redirect).

Sibling: local engineer loop lives in [`dpk-build`](https://github.com/dpkimball/dpk-build) (`make b`). This repo owns **remote** CI (reusable workflows, base images, deploy families). GHCR image names such as `keepsake-fastapi` stay stable for now.

[![Build and Push Base Images](https://github.com/dpkimball/dpk-ci/actions/workflows/build-base-images.yml/badge.svg)](https://github.com/dpkimball/dpk-ci/actions/workflows/build-base-images.yml)

This repository is the **central source of truth** for:
1. **Base Docker images** used across all Keepsake services
2. **Reusable GitHub Actions workflows** for consistent CI/CD across all repos

## Purpose

### Base Images
Base images contain all dependencies (Python packages, Node.js packages, system libraries) but no application code. This allows for:
- **Faster builds**: Dependencies are cached and only rebuilt when dependency files change
- **Shared images**: Multiple services can use the same base image
- **Independent versioning**: Base images are versioned separately from application code

### Reusable Workflows
Comprehensive GitHub Actions workflows that all Keepsake repos can use via `workflow_call`:
- **Python package workflow**: Complete test, build, and publish pipeline for Python libraries
- **AI module workflow**: Complete test and Docker image build pipeline for AI services

**Never** `runs-on: ubuntu-latest` (or other GitHub-hosted images). Always self-hosted. See `docs/reusable-workflows.md`.

## Structure

```text
.
├── .github/workflows/
│   ├── build-base-images.yml                    # Builds and pushes base images
│   ├── test-and-build-ai.yml                   # Comprehensive workflow for AI modules
│   └── test-build-publish-python-package.yml  # Comprehensive workflow for Python packages
├── base-images/                  # Base image Dockerfiles
│   ├── fastapi/                  # FastAPI services base image
│   ├── dagster/                  # Dagster services base image
│   └── frontend/                 # Frontend base image
└── docs/                         # Documentation
```

## Base Images

### FastAPI Base Image (`keepsake-fastapi`)

**Location**: `base-images/fastapi/Dockerfile.base`

Contains:
- Python 3.10
- System dependencies (Mediapipe, OpenCV, etc.)
- `uv` package manager
- All public Python dependencies (FastAPI, Uvicorn, etc.)
- **No private PyPI dependencies** (keepsake-services installed in app images)

**Used by**:
- `keepsake` (main backend)
- `dpk-dashboard` (dashboard backend)
- `dpk-agent` (LangGraph + FastAPI)

**Registry**: `ghcr.io/dpkimball/keepsake-fastapi:latest`

### Dagster Base Image (`keepsake-dagster`)

**Location**: `base-images/dagster/Dockerfile.base`

Contains:
- Python 3.10
- System dependencies
- `uv` package manager
- All public Dagster dependencies (dagster, dagster-webserver, dagster-daemon, etc.)
- **No private PyPI dependencies**

**Used by**:
- `story-runner` (all Dagster jobs: text-decipher, image-decipher, audio-decipher, video-decipher, story-maker)
- Future Dagster services (image-ai, audio-ai, video-ai, text-ai)

**Registry**: `ghcr.io/dpkimball/keepsake-dagster:latest`

### Frontend Base Image (`keepsake-frontend-base`)

**Location**: `base-images/frontend/Dockerfile.base`

Contains:
- Node.js 20
- All npm dependencies from `package.json`
- Playwright browsers (for testing)

**Used by**:
- `keepsake-frontend` (production and test images)

**Registry**: `ghcr.io/dpkimball/keepsake-frontend-base:latest`

## Workflows

### Build Base Images

**File**: `.github/workflows/build-base-images.yml`

**Triggers**:
- Manual (`workflow_dispatch`)
- When dependency files change:
  - `base-images/fastapi/Dockerfile.base` or `pyproject.toml` (FastAPI)
  - `base-images/dagster/Dockerfile.base` (Dagster)
  - `base-images/frontend/Dockerfile.base` or `package.json` (frontend)
- Weekly schedule (Sundays at midnight) for security updates

**Actions**:
- Builds base images for FastAPI, Dagster, and frontend
- Pushes to GHCR with tags: `latest` and `sha-{commit-sha}`
- Uses GitHub-hosted runners (`ubuntu-latest`) - no private PyPI needed
- Uses GitHub Actions cache for faster builds

## Usage in Application Repos

### Using Base Images

Application Dockerfiles reference base images from GHCR:

```dockerfile
# In keepsake/backend/Dockerfile (FastAPI service)
ARG BASE_IMAGE=ghcr.io/dpkimball/keepsake-fastapi:latest
FROM ${BASE_IMAGE} AS base-stage
# ... rest of Dockerfile

# In story-runner/dagster/Dockerfile (Dagster service)
ARG BASE_IMAGE=ghcr.io/dpkimball/keepsake-dagster:latest
FROM ${BASE_IMAGE} AS base-stage
# ... rest of Dockerfile
```

### Using Reusable Workflows

All Keepsake repos can use comprehensive reusable workflows via `workflow_call`:

**For Python Packages** (like `binder-client` / PyPI `dpk-client`, `binder-sdk`):
```yaml
jobs:
  ci:
    uses: dpkimball/dpk-ci/.github/workflows/test-build-publish-python-package.yml@master
    with:
      package_name: my-package
      coverage_package_name: my_package
      test_paths: tests
      python_versions: '["3.10", "3.11", "3.12"]'
    secrets: inherit
```

**For AI Modules** (like `image-ai`, `audio-ai`, `video-ai`, `text-ai`):
```yaml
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

See `docs/reusable-workflows.md` for complete documentation.

## Rebuilding Base Images

Base images are automatically rebuilt when:
1. Dependency files change (pyproject.toml, package.json)
2. Weekly schedule (security updates)
3. Manual trigger via GitHub Actions

### Building Locally for Development

For local development, you can build base images and push them to your local Docker registry:

```bash
# Build and push FastAPI base image to local registry
make build-base-fastapi push-base-fastapi

# Build and push all base images
make build-base-all push-base-all
```

**Local Registry**: Images are tagged for `localhost:30500` (default local registry NodePort)

**Note**: Frontend base image requires `package.json` from the keepsake repo. Copy it first:
```bash
cp ../keepsake/frontend/package.json base-images/frontend/
```

### Building via GitHub Actions

To manually rebuild via GitHub Actions:
1. Go to Actions → "Build and Push Base Images"
2. Click "Run workflow"
3. Select branch and run

## Versioning

Base images are tagged with:
- `latest`: Most recent build (always updated)
- `sha-{commit-sha}`: Specific commit version for reproducibility

**Application repos should reference `:latest`** to always get the most recent dependencies.

## Documentation

- **`docs/requirements-gathering.md`**: Complete requirements and architecture documentation
- **`docs/reusable-workflows.md`**: Documentation for all reusable workflows
- **`docs/image-architecture.mmd`**: Mermaid diagram showing the Docker image architecture

## Secrets Required

Base image builds don't require secrets (use GitHub-hosted runners).

Reusable workflows that need private PyPI access require:
- `PRIVATE_PYPI_URL`: URL for private PyPI server
- `PRIVATE_PYPI_USERNAME`: Username for private PyPI
- `PRIVATE_PYPI_PASSWORD`: Password for private PyPI
- `PAT_WORKFLOWGITACTION`: PAT for GHCR login, cross-repo checkout, and other automation (not infra PR author). Rust binary image pushes (`build-rust-binary-image.yml`) log in as `github.repository_owner` with this PAT, matching `deploy-qa.yml` and `promote-local-to-ghcr.yml`.
- `PAT_INFRA_PR`: PAT for automated **dpk-infra** Helm PRs only. Must belong to the agent/automation GitHub account, not a personal account token (PR author follows the token owner).
- `GITHUB_TOKEN`: Automatically provided. Used as the GHCR login fallback only when `PAT_WORKFLOWGITACTION` is unset.

Set `PAT_INFRA_PR` at the **organization** level (or on each consumer repo that uses `deploy-qa` / `secrets: inherit`) with `repo` + `pull_requests: write` on `dpk-infra`.

