# Backend Base Image

This base image contains all Python dependencies for the Keepsake backend, but no application code.

## What's Included

- Python 3.10
- System dependencies:
  - Mediapipe dependencies (libgl1-mesa-dri, libglib2.0-0, etc.)
  - OpenCV (python3-opencv)
- `uv` package manager
- All Python dependencies from `pyproject.toml` (installed but project not linked)

## What's NOT Included

- Application code (`app/` directory)
- Scripts (`scripts/` directory)
- Alembic configuration
- Application-specific files

## Building

```bash
docker build -f Dockerfile.base -t ghcr.io/dpkimball/keepsake-backend-base:latest .
```

## Usage

Application Dockerfiles use this as a base:

```dockerfile
ARG BASE_IMAGE=ghcr.io/dpkimball/keepsake-backend-base:latest
FROM ${BASE_IMAGE} AS base-stage

# Copy application code
COPY ./app /app/app
COPY ./scripts /app/scripts

# Sync project (links application code)
RUN uv sync
```

## When to Rebuild

Rebuild this base image when:
- `pyproject.toml` dependencies change
- System dependencies need updates
- Security patches are needed

The CI/CD workflow automatically rebuilds when `pyproject.toml` changes.

