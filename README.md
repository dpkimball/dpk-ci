# Keepsake Base Images

This repository contains Docker base images and CI/CD workflows for building and managing base images used across the Keepsake project.

## Purpose

Base images contain all dependencies (Python packages, Node.js packages, system libraries) but no application code. This allows for:
- **Faster builds**: Dependencies are cached and only rebuilt when dependency files change
- **Shared images**: Multiple services (keepsake-backend, keepsake-brain) can use the same base image
- **Independent versioning**: Base images are versioned separately from application code

## Structure

```
.
├── .github/workflows/          # CI/CD workflows for building base images
├── base-images/                 # Base image Dockerfiles
│   ├── backend/                # Python backend base image
│   └── frontend/               # Node.js frontend base image
└── scripts/                    # Utility scripts
```

## Base Images

### Backend Base Image (`keepsake-backend-base`)

**Location**: `base-images/backend/Dockerfile.base`

Contains:
- Python 3.10
- System dependencies (Mediapipe, OpenCV, etc.)
- `uv` package manager
- All Python dependencies from `pyproject.toml` (but no application code)

**Used by**:
- `keepsake-backend`
- `keepsake-brain`

**Registry**: `ghcr.io/dpkimball/keepsake-backend-base:latest`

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
  - `base-images/backend/Dockerfile.base` or `pyproject.toml` (backend)
  - `base-images/frontend/Dockerfile.base` or `package.json` (frontend)
- Weekly schedule (Sundays at midnight) for security updates

**Actions**:
- Builds base images for backend and frontend
- Pushes to GHCR with tags: `latest` and `sha-{commit-sha}`
- Uses GitHub Actions cache for faster builds

## Usage in Application Repos

Application Dockerfiles reference base images from GHCR:

```dockerfile
# In keepsake/backend/Dockerfile
ARG BASE_IMAGE=ghcr.io/dpkimball/keepsake-backend-base:latest
FROM ${BASE_IMAGE} AS base-stage
# ... rest of Dockerfile
```

## Rebuilding Base Images

Base images are automatically rebuilt when:
1. Dependency files change (pyproject.toml, package.json)
2. Weekly schedule (security updates)
3. Manual trigger via GitHub Actions

To manually rebuild:
1. Go to Actions → "Build and Push Base Images"
2. Click "Run workflow"
3. Select branch and run

## Versioning

Base images are tagged with:
- `latest`: Most recent build
- `sha-{commit-sha}`: Specific commit version

Application repos should pin to specific SHA tags for production use.

## Secrets Required

- `PRIVATE_PYPI_URL`: URL for private PyPI server
- `PRIVATE_PYPI_USERNAME`: Username for private PyPI
- `PRIVATE_PYPI_PASSWORD`: Password for private PyPI
- `GITHUB_TOKEN`: Automatically provided (for pushing to GHCR)

