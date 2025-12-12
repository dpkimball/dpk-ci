# Reusable Workflows Documentation

## Overview

The `keepsake-images` repository provides reusable GitHub Actions workflows that all Keepsake repos can use via `workflow_call`. This eliminates duplication and ensures consistent CI/CD patterns across the ecosystem.

## Available Workflows

### 1. `build-image.yml`
Builds a Docker image with support for base images, build args, and caching.

**Usage:**
```yaml
jobs:
  build:
    uses: dpkimball/keepsake-images/.github/workflows/reusable/build-image.yml@master
    with:
      image_name: keepsake-backend
      dockerfile_path: ./Dockerfile
      base_image: ghcr.io/dpkimball/keepsake-fastapi:latest
      runner: self-hosted
    secrets: inherit
```

**Inputs:**
- `image_name` (required): Name of the image
- `dockerfile_path` (optional): Path to Dockerfile (default: `./Dockerfile`)
- `context_path` (optional): Build context (default: `.`)
- `base_image` (optional): Base image to use
- `build_args` (optional): Additional build arguments (JSON string)
- `pypi_url` (optional): Private PyPI URL
- `pypi_username` (optional): Private PyPI username
- `pypi_password` (optional): Private PyPI password
- `runner` (optional): Runner type (default: `self-hosted`)

**Outputs:**
- `image_tag`: Full image tag
- `image_digest`: Image digest

### 2. `push-image.yml`
Pushes a Docker image to GHCR with proper tagging (PR tags, SHA tags, latest).

**Usage:**
```yaml
jobs:
  push:
    needs: build
    uses: dpkimball/keepsake-images/.github/workflows/reusable/push-image.yml@master
    with:
      image_name: keepsake-backend
      image_tag: ${{ needs.build.outputs.image_tag }}
      tag_pr: true
      pr_number: ${{ github.event.pull_request.number }}
    secrets: inherit
```

**Inputs:**
- `image_name` (required): Name of the image
- `image_tag` (required): Tag from build-image output
- `tag_pr` (optional): Whether to create PR tag (default: `false`)
- `pr_number` (optional): PR number (if `tag_pr` is true)
- `runner` (optional): Runner type (default: `self-hosted`)

### 3. `setup-python.yml`
Sets up Python 3.10 and uv with caching.

**Usage:**
```yaml
jobs:
  setup:
    uses: dpkimball/keepsake-images/.github/workflows/reusable/setup-python.yml@master
    with:
      python_version: '3.10'
      enable_cache: true
    secrets: inherit
```

**Inputs:**
- `python_version` (optional): Python version (default: `3.10`)
- `enable_cache` (optional): Enable uv cache (default: `true`)

### 4. `configure-pypi.yml`
Configures private PyPI access for uv or pip.

**Usage:**
```yaml
jobs:
  configure:
    uses: dpkimball/keepsake-images/.github/workflows/reusable/configure-pypi.yml@master
    with:
      pypi_url: ${{ secrets.PRIVATE_PYPI_URL }}
      pypi_username: ${{ secrets.PRIVATE_PYPI_USERNAME }}
      pypi_password: ${{ secrets.PRIVATE_PYPI_PASSWORD }}
      package_manager: uv
    secrets: inherit
```

**Inputs:**
- `pypi_url` (required): Private PyPI URL
- `pypi_username` (optional): Private PyPI username
- `pypi_password` (optional): Private PyPI password
- `package_manager` (optional): `uv` or `pip` (default: `uv`)

## Example: Complete Build and Push Workflow

Here's how a repo would use these reusable workflows:

```yaml
name: Build and Push

on:
  push:
    branches: [master]
  pull_request:
    types: [opened, synchronize, reopened]

jobs:
  build:
    uses: dpkimball/keepsake-images/.github/workflows/reusable/build-image.yml@master
    with:
      image_name: my-service
      base_image: ghcr.io/dpkimball/keepsake-fastapi:latest
      pypi_url: ${{ secrets.PRIVATE_PYPI_URL }}
      pypi_username: ${{ secrets.PRIVATE_PYPI_USERNAME }}
      pypi_password: ${{ secrets.PRIVATE_PYPI_PASSWORD }}
    secrets: inherit

  push:
    needs: build
    uses: dpkimball/keepsake-images/.github/workflows/reusable/push-image.yml@master
    with:
      image_name: my-service
      image_tag: ${{ needs.build.outputs.image_tag }}
      tag_pr: ${{ github.event_name == 'pull_request' }}
      pr_number: ${{ github.event.pull_request.number }}
    secrets: inherit
```

## Benefits

1. **Consistency**: All repos use the same build/push logic
2. **Maintainability**: Fix bugs or add features in one place
3. **Standardization**: Ensures all images follow the same patterns
4. **Reduced Duplication**: No need to copy/paste workflow code
5. **Versioning**: Can pin to specific versions or use `@master` for latest

### 5. `build-python-package.yml`
Builds Python packages (wheels and source distributions) using `uv` and `python -m build`.

**Usage:**
```yaml
jobs:
  build:
    uses: dpkimball/keepsake-images/.github/workflows/reusable/build-python-package.yml@master
    with:
      package_name: keepsake-services
      pypi_url: ${{ secrets.PRIVATE_PYPI_URL }}
      pypi_username: ${{ secrets.PRIVATE_PYPI_USERNAME }}
      pypi_password: ${{ secrets.PRIVATE_PYPI_PASSWORD }}
    secrets: inherit
```

**Inputs:**
- `package_name` (required): Name of the package
- `python_version` (optional): Python version (default: `3.10`)
- `pypi_url` (optional): Private PyPI URL for dependencies
- `pypi_username` (optional): Private PyPI username
- `pypi_password` (optional): Private PyPI password
- `clean_build` (optional): Clean before building (default: `true`)
- `runner` (optional): Runner type (default: `self-hosted`)

**Outputs:**
- `wheel_path`: Path to built wheel file
- `sdist_path`: Path to built source distribution
- `package_version`: Package version from pyproject.toml

### 6. `publish-python-package.yml`
Publishes Python packages to PyPI using twine.

**Usage:**
```yaml
jobs:
  publish:
    needs: build
    uses: dpkimball/keepsake-images/.github/workflows/reusable/publish-python-package.yml@master
    with:
      package_name: keepsake-services
      pypi_url: ${{ secrets.PRIVATE_PYPI_URL }}
      pypi_username: ${{ secrets.PRIVATE_PYPI_USERNAME }}
      pypi_password: ${{ secrets.PRIVATE_PYPI_PASSWORD }}
      wheel_artifact_name: python-wheel-keepsake-services
      sdist_artifact_name: python-sdist-keepsake-services
    secrets: inherit
```

**Inputs:**
- `package_name` (required): Name of the package
- `pypi_url` (required): Private PyPI URL
- `pypi_username` (required): Private PyPI username
- `pypi_password` (required): Private PyPI password
- `wheel_artifact_name` (optional): Wheel artifact name (default: `python-wheel`)
- `sdist_artifact_name` (optional): Sdist artifact name (default: `python-sdist`)
- `upload_wheel` (optional): Upload wheel (default: `true`)
- `upload_sdist` (optional): Upload sdist (default: `true`)
- `skip_existing` (optional): Skip if version exists (default: `false`)
- `runner` (optional): Runner type (default: `self-hosted`)

### 7. `test-python-package.yml`
Runs tests on Python packages using pytest.

**Usage:**
```yaml
jobs:
  test:
    uses: dpkimball/keepsake-images/.github/workflows/reusable/test-python-package.yml@master
    with:
      package_name: keepsake-services
      coverage: true
      test_args: '--cov=keepsake_services --cov-report=xml'
    secrets: inherit
```

**Inputs:**
- `package_name` (required): Name of the package
- `python_version` (optional): Python version (default: `3.10`)
- `pypi_url` (optional): Private PyPI URL for dependencies
- `pypi_username` (optional): Private PyPI username
- `pypi_password` (optional): Private PyPI password
- `test_command` (optional): Test command (default: `pytest`)
- `test_args` (optional): Additional test arguments
- `coverage` (optional): Generate coverage (default: `false`)
- `runner` (optional): Runner type (default: `self-hosted`)

**Outputs:**
- `test_result`: Test result (success or failure)
- `coverage_path`: Path to coverage report (if generated)

### 8. `lint-python-package.yml`
Runs linting checks on Python packages using ruff (or other linters).

**Usage:**
```yaml
jobs:
  lint:
    uses: dpkimball/keepsake-images/.github/workflows/reusable/lint-python-package.yml@master
    with:
      package_name: keepsake-services
      format_check: true
    secrets: inherit
```

**Inputs:**
- `package_name` (required): Name of the package
- `python_version` (optional): Python version (default: `3.10`)
- `linter` (optional): Linter to use (default: `ruff`)
- `lint_command` (optional): Lint command (default: `ruff check`)
- `lint_args` (optional): Additional lint arguments
- `format_check` (optional): Check formatting (default: `false`)
- `runner` (optional): Runner type (default: `self-hosted`)

### 9. `test-build-publish-python-package.yml`
**Comprehensive workflow** that combines test, build, and publish in one reusable workflow. Based on the story-runner CI pattern. Perfect for `dpk-client`, `keepsake-services`, and other Python packages.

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
    uses: dpkimball/keepsake-images/.github/workflows/reusable/test-build-publish-python-package.yml@master
    with:
      package_name: dpk-client
      coverage_package_name: dpk_client
      test_paths: tests/test_config.py tests/test_emotion_lexicon.py
      python_versions: '["3.10", "3.11", "3.12"]'
      run_lint: false
      lint_command: ruff check .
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

## Example: Complete Python Package Workflow

Here's how a Python library repo (like `dpk-client` or `keepsake-services`) would use these workflows:

```yaml
name: Test and Build

on:
  push:
    branches: [master]
  pull_request:
    branches: [master]

jobs:
  lint:
    uses: dpkimball/keepsake-images/.github/workflows/reusable/lint-python-package.yml@master
    with:
      package_name: keepsake-services
    secrets: inherit

  test:
    uses: dpkimball/keepsake-images/.github/workflows/reusable/test-python-package.yml@master
    with:
      package_name: keepsake-services
      coverage: true
      pypi_url: ${{ secrets.PRIVATE_PYPI_URL }}
      pypi_username: ${{ secrets.PRIVATE_PYPI_USERNAME }}
      pypi_password: ${{ secrets.PRIVATE_PYPI_PASSWORD }}
    secrets: inherit

  build:
    needs: [lint, test]
    if: github.event_name == 'push' && github.ref == 'refs/heads/master'
    uses: dpkimball/keepsake-images/.github/workflows/reusable/build-python-package.yml@master
    with:
      package_name: keepsake-services
      pypi_url: ${{ secrets.PRIVATE_PYPI_URL }}
      pypi_username: ${{ secrets.PRIVATE_PYPI_USERNAME }}
      pypi_password: ${{ secrets.PRIVATE_PYPI_PASSWORD }}
    secrets: inherit

  publish:
    needs: build
    if: github.event_name == 'push' && github.ref == 'refs/heads/master'
    uses: dpkimball/keepsake-images/.github/workflows/reusable/publish-python-package.yml@master
    with:
      package_name: keepsake-services
      pypi_url: ${{ secrets.PRIVATE_PYPI_URL }}
      pypi_username: ${{ secrets.PRIVATE_PYPI_USERNAME }}
      pypi_password: ${{ secrets.PRIVATE_PYPI_PASSWORD }}
      wheel_artifact_name: python-wheel-keepsake-services
      sdist_artifact_name: python-sdist-keepsake-services
    secrets: inherit
```

## Example: Using the Comprehensive Workflow (Recommended)

For Python packages like `dpk-client` or `keepsake-services`, you can use the comprehensive workflow that combines everything:

```yaml
name: Test and Build

on:
  push:
    branches: [main, master, develop]
  pull_request:
    branches: [main, master, develop]

jobs:
  ci:
    uses: dpkimball/keepsake-images/.github/workflows/reusable/test-build-publish-python-package.yml@master
    with:
      package_name: dpk-client
      coverage_package_name: dpk_client
      test_paths: tests/test_config.py tests/test_emotion_lexicon.py
      python_versions: '["3.10", "3.11", "3.12"]'
      run_lint: false
    secrets:
      PRIVATE_PYPI_URL: ${{ secrets.PRIVATE_PYPI_URL }}
      PRIVATE_PYPI_USERNAME: ${{ secrets.PRIVATE_PYPI_USERNAME }}
      PRIVATE_PYPI_PASSWORD: ${{ secrets.PRIVATE_PYPI_PASSWORD }}
```

This single workflow call replaces the entire `test-and-build.yml` file and provides:
- Matrix testing across Python versions
- Coverage generation and Codecov upload
- Wheel and sdist building
- Private PyPI publishing
- Optional linting

## Future Workflows

Additional reusable workflows planned:
- `deploy-k8s.yml` - Deploy to Kubernetes using Helm
- `tag-image.yml` - Generate image tags
- `security-scan.yml` - Scan images for vulnerabilities

## Migration Guide

To migrate an existing workflow to use reusable workflows:

1. Identify common steps (build, push, setup, etc.)
2. Replace with `workflow_call` to appropriate reusable workflow
3. Map existing inputs/outputs to reusable workflow inputs
4. Test thoroughly
5. Remove duplicate code

## Contributing

When adding new reusable workflows:

1. Create workflow in `.github/workflows/reusable/`
2. Document inputs, outputs, and usage in this file
3. Add examples
4. Update requirements-gathering.md if needed
5. Test with at least one consuming repo

