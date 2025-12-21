# Reusable Workflows Documentation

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

### 2. `test-and-build-ai.yml`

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

## Contributing

When adding new reusable workflows:

1. Create workflow in `.github/workflows/`
2. Document inputs, outputs, and usage in this file
3. Add examples
4. Update requirements-gathering.md if needed
5. Test with at least one consuming repo

---

## Future Workflows

Additional reusable workflows planned:
- `deploy-k8s.yml` - Deploy to Kubernetes using Helm
- `security-scan.yml` - Scan images for vulnerabilities
