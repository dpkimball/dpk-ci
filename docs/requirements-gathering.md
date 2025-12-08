# Base Images Requirements Gathering (Updated for 3‑Layer Architecture)

## Purpose
This document defines the base‑image strategy and shared GitHub workflow model for the **entire Keepsake ecosystem**. This repository (`keepsake-images`) serves two critical functions:

1. **Central source of truth for ALL base images** across all Keepsake services
2. **Central repository for reusable GitHub Actions workflows** that all repos can use via `workflow_call`

This replaces earlier assumptions and now reflects the standardized **3‑layer build architecture** used across FastAPI, Dagster (including all story-runner jobs), and future Python services. The goal is to dramatically speed up development and QA builds by publishing reusable base images to GHCR, while also standardizing CI/CD workflows across all repos to reduce duplication and ensure consistency.

---

# 1. Three‑Layer Image Architecture

All Python services (FastAPI, LangGraph/Brain, Dagster orchestrators, etc.) use the same image layering model:

## **Layer 1 — Base Image**
Example names:
- `keepsake-fastapi`
- `keepsake-dagster`

**Contents**
- Python 3.10  
- `uv` package manager  
- OS dependencies (curl, libpq, build-essential, etc.)  
- Public Python dependencies (FastAPI/Uvicorn OR Dagster/etc.)
- No private PyPI dependencies  
- No application code  

**Built on:** GitHub‑hosted runners (safe because no private deps)

**Purpose**
- Serves as a reusable foundation for all repos  
- Enables DEV + QA to build quickly  
- Ensures consistent environments across services  
- Greatly reduces downstream build time  

---

## **Layer 2 — App Image**
Example names:
- `keepsake-fastapi-backend`
- `keepsake-dagster-app`

**Contents**
- Application source code  
- Private PyPI dependencies (`keepsake-services`, etc.)  
- Runtime entrypoints  

**Built on:** Self‑hosted runners (required for private PyPI)

**Purpose**
- Production‑ready image used in QA and cluster deployments  
- Only includes what is needed to run the app  
- Inherits everything from the base image to reduce installation time  

---

## **Layer 3 — Test Image**
Example names:
- `keepsake-fastapi-backend-test`
- `keepsake-dagster-test`

**Contents**
- Test-only packages (pytest, pytest-cov, mocks)  
- Test resources  
- Any additional debugging tools  

**Built on:** Self‑hosted runners

**Purpose**
- Used for CI test pipelines  
- Inherits the full app image + adds test tools  
- Prevents test dependencies from bloating production images  

---

# 2. Ecosystem Scope

**This repository is the central source of truth for ALL base images across the entire Keepsake project.**

This repo will manage base images and shared workflows for:

### **Python Services**

#### **FastAPI Services**
- `keepsake` (main backend)
- `dpk-dashboard` (dashboard backend)
- `keepsake-brain` (LangGraph + FastAPI)

#### **Dagster Services**
- **Story-Runner Dagster Jobs** (all pipelines):
  - `text-decipher` (text processing pipeline)
  - `image-decipher` (image processing pipeline)
  - `audio-decipher` (audio processing pipeline)
  - `video-decipher` (video processing pipeline)
  - `story-maker` (story generation pipeline)
  - Dagster webserver and daemon components
- **Future Dagster Services**:
  - `image-ai`, `audio-ai`, `video-ai`, `text-ai` (AI pipeline services)
  - Any additional Dagster orchestrators

#### **Other Python Microservices**
- Any future Python services in the Keepsake ecosystem

### **Rust**
- Not included at this time  
- Can be added later if multiple Rust services appear  

**Rationale**: Rust builds are fast and isolated today; no shared base layer needed yet.

### **Scope Principle**
**All base images for the entire project are managed here.** This ensures:
- Consistent build environments across all services
- Centralized dependency management
- Single source of truth for base image versions
- Shared CI/CD workflows for all Python services

---

# 3. Dependency Management

### Base Images
- Include all **public** dependencies (FastAPI, Dagster, pydantic, uvicorn, etc.)
- Exclude anything requiring **private PyPI** (`keepsake-services`, internal wheels)

### App Images
- Install private dependencies  
- Use the self‑hosted runner’s access to private PyPI  

### Optional Future
- A “base-with-services” layer if private deps become stable and frequently reused  

---

# 4. Build Infrastructure

### Base Images (Layer 1)
- Built on **GitHub‑hosted runners**
- Needs no secrets or private package access  
- Fast and cheap  
- Triggers:
  - Changes to Dockerfile.base
  - Changes to `pyproject.toml` / `uv.lock` (FastAPI)
  - Changes to Dagster dependency files
  - Weekly cron for security patches
  - Manual rebuild

### App + Test Images (Layers 2 & 3)
- Built on **self‑hosted runners**
- Required for private PyPI  
- Can leverage local Docker caching to further reduce build times  

---

# 5. Versioning and Tagging Strategy

### Tags for Base Images
- `latest`
- `sha-{commit}`
- Dependency hash:
  - `pyproject-sha256-{hash}`
  - For Dagster: `requirements-sha256-{hash}`

### Why dependency hashes?
- Guarantees deterministic builds  
- Enables app images to explicitly pin base versions  
- Prevents unnecessary rebuilds  

---

# 6. Integration With Application Repos

Application repos will:

1. **Reference base images** from GHCR in their Dockerfiles  
2. Use **reusable workflows** from this repo via `workflow_call` for common tasks:
   - Building Docker images (`build-image.yml`)
   - Pushing images to GHCR (`push-image.yml`)
   - Configuring PyPI access (`configure-pypi.yml`)
   - Setting up Python/uv environments (`setup-python.yml`)
   - Tagging images (PR tags, SHA tags, latest)
   - Running tests (future)
   - Deploying to Kubernetes (future)
3. Only rebuild images when:
   - App code changes
   - Private dependency versions change
   - Base image tag changes  

### Reusable Workflows Available
All repos can call workflows from `keepsake-images/.github/workflows/reusable/`:

#### **Docker Image Workflows**
- `build-image.yml` - Build Docker image with base image support
- `push-image.yml` - Push image to GHCR with proper tagging
- `setup-python.yml` - Set up Python 3.10 and uv with caching
- `configure-pypi.yml` - Configure private PyPI access

#### **Python Package Workflows** (for libraries like `dpk-client`, `keepsake-services`)
- `build-python-package.yml` - Build wheels and source distributions
- `publish-python-package.yml` - Publish to private PyPI using twine
- `test-python-package.yml` - Run tests with pytest and coverage
- `lint-python-package.yml` - Run linting with ruff

#### **Future Workflows**
- `deploy-k8s.yml` - Deploy to Kubernetes using Helm
- `tag-image.yml` - Generate image tags
- `security-scan.yml` - Scan images for vulnerabilities

See `docs/reusable-workflows.md` for complete usage documentation.

### Behavior if base image doesn't exist
- Workflows will validate existence  
- Fallback: rebuild base image automatically or fail with clear diagnostics  

---

# 7. Rebuild Triggers Summary

### Base Image Rebuilds When:
- Public dependency files change  
- Base Dockerfile changes  
- Weekly scheduled patch rebuild  
- Manual request  

### App Image Rebuilds When:
- Application code changes  
- Private dependency wheels change  
- Base image tag changes  

### Test Image Rebuilds When:
- Tests change  
- App image tag changes  

---

# 8. Multi‑Repository Support

This repo provides:

### For all Keepsake Python repos
- Shared base images  
- Shared CI workflows  
- Consistent image versioning  
- Deterministic build pipelines  

### Repos currently expected to use these bases
- `keepsake` (main FastAPI backend)
- `dpk-dashboard` (dashboard FastAPI backend)
- `keepsake-brain` (LangGraph + FastAPI)
- `story-runner` (all Dagster jobs: text-decipher, image-decipher, audio-decipher, video-decipher, story-maker)
- Future Dagster repos (image‑ai, audio‑ai, video‑ai, text‑ai)
- Any other Python microservices in the Keepsake ecosystem

### Future-ready
The system supports:
- Additional Python microservices  
- Additional Dagster services  
- Optional Rust integration later  

---

# 9. Local Development

Developers may:

- Pull base images directly from GHCR  
- Build base images locally using `make base-image`  
- Override base-image tags via `.env.dev`  
- Use local private PyPI when needed  

Local base images **should not** be pushed to GHCR unless explicitly testing QA deployments.

---

# 10. Performance Targets

### Base Image Build Time
- Target: **< 2 minutes** on GitHub-hosted runners

### App Image Build Time
- Target: **< 45 seconds** due to dependency cache reuse

### Test Image Build Time
- Target: **< 20 seconds** on top of App image

### Benefit Goal
- Reduce end‑to‑end CI pipeline time by **60–80%**

---

# 11. Security and Maintenance

- Weekly automatic rebuild of all base images  
- Vulnerability scanning (Trivy or GH Advanced Security)  
- Option to pin base image versions in production  
- Alerts when upstream Python images require refresh  

---

# 12. Decisions Needed (Next Step)

### Immediate
1. Confirm the dependency scope for FastAPI base  
2. Confirm the dependency scope for Dagster base  
3. Approve the tagging strategy  
4. Approve that Rust is excluded for now  

### Future
1. Decide whether to support a “base-with-services” tier  
2. Add automated dependency file hash detection  
3. Introduce automated security scanning at base-layer level  

---

# 13. Current Assumptions
- Base images remain stable and infrequently rebuilt  
- Application images rebuild often  
- Test images rebuild only when necessary  
- Base images dramatically speed up DEV + QA workflows  
- This repo becomes the **central source of truth** for all shared CI logic  

---

# 14. Notes
- Base images are an optimization layer but increasingly essential as services multiply  
- Shared workflows prevent drift across repos  
- This structure scales cleanly as more services, pipelines, and environments are added  