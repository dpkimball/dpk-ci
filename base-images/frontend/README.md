# Frontend Base Image

This base image contains all Node.js dependencies and Playwright browsers for the Keepsake frontend, but no application code.

## What's Included

- Node.js 20
- All npm dependencies from `package.json` (via `npm ci`)
- Playwright browsers (for testing)

## What's NOT Included

- Application source code
- Built application (`dist/`)
- Test files

## Building

```bash
docker build -f Dockerfile.base -t ghcr.io/dpkimball/keepsake-frontend-base:latest .
```

## Usage

Application Dockerfiles use this as a base:

```dockerfile
ARG BASE_IMAGE=ghcr.io/dpkimball/keepsake-frontend-base:latest
FROM ${BASE_IMAGE} AS base-stage

# Copy application code
COPY ./ /app/

# Build the application (dependencies already installed)
RUN npm run build
```

## When to Rebuild

Rebuild this base image when:
- `package.json` dependencies change
- `package-lock.json` changes
- Playwright browser updates are needed
- Security patches are needed

The CI/CD workflow automatically rebuilds when `package.json` or `package-lock.json` changes.

