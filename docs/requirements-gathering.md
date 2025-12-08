# Base Images Requirements Gathering

## Purpose
This document captures requirements and decisions for the base image infrastructure to ensure we build the right solution.

## Questions to Answer

### 1. Base Image Scope

**Question**: What should be included in base images?

**Current Understanding**:
- Backend base: Python dependencies (excluding `keepsake-services`)
- Frontend base: Node.js dependencies + Playwright browsers

**Open Questions**:
- [ ] Should base images include ALL public dependencies, or only frequently-changing ones?
- [ ] Should we have separate base images for dev vs production dependencies?
- [ ] Should `keepsake-brain` use the same backend base, or a different one?

### 2. Dependency Management

**Question**: How should `keepsake-services` be handled?

**Current Approach**:
- Base image excludes `keepsake-services` (requires private PyPI)
- App image installs `keepsake-services` on top of base

**Open Questions**:
- [ ] Is this the desired approach, or should we handle it differently?
- [ ] Are there other dependencies that require private PyPI?
- [ ] Should we create a "base-with-services" variant for faster app builds?

### 3. Build Infrastructure

**Question**: Where should base images be built?

**Current Setup**:
- GitHub-hosted runners (`ubuntu-latest`)
- No private PyPI access needed (excludes `keepsake-services`)

**Open Questions**:
- [ ] Is GitHub-hosted acceptable, or do we need self-hosted for other reasons?
- [ ] What are the performance requirements (build time, cache strategy)?
- [ ] Should base images be built on a schedule or only on dependency changes?

### 4. Image Storage and Versioning

**Question**: How should base images be tagged and stored?

**Current Approach**:
- Stored in GHCR: `ghcr.io/dpkimball/keepsake-backend-base`
- Tags: `latest` and `sha-{commit-sha}`

**Open Questions**:
- [ ] Should we use semantic versioning for base images?
- [ ] How long should old base images be retained?
- [ ] Should we tag by dependency file hash (pyproject.toml, package.json)?

### 5. Integration with Application Builds

**Question**: How do application builds use base images?

**Current Understanding**:
- App Dockerfiles reference base images from GHCR
- App builds happen on self-hosted runners (need private PyPI for `keepsake-services`)

**Open Questions**:
- [ ] Should app builds always use `latest` base, or pin to specific versions?
- [ ] What happens if base image doesn't exist (fallback behavior)?
- [ ] Should we validate base image exists before app builds?

### 6. Rebuild Triggers

**Question**: When should base images be rebuilt?

**Current Triggers**:
- Manual (`workflow_dispatch`)
- Push to base image Dockerfiles
- Weekly schedule (security updates)

**Open Questions**:
- [ ] Should we trigger on `pyproject.toml`/`package.json` changes in keepsake repo?
- [ ] How do we detect dependency file changes from keepsake repo?
- [ ] Should we use webhooks or polling?

### 7. Multi-Repository Support

**Question**: Which repositories should use these base images?

**Current Understanding**:
- `keepsake` (backend, frontend)
- `keepsake-brain` (backend base)

**Open Questions**:
- [ ] Are there other repos that should use these base images?
- [ ] Should each repo have its own base image, or share?
- [ ] How do we handle different dependency requirements across repos?

### 8. Local Development

**Question**: How should developers use base images locally?

**Current Understanding**:
- Developers can build base images locally for faster iteration
- Local builds can use local PyPI if needed

**Open Questions**:
- [ ] Should local base images be pushed to GHCR, or stay local?
- [ ] How do we sync local base images with CI/CD base images?
- [ ] Should `make base-image` target exist in application repos?

### 9. Performance and Caching

**Question**: What are the performance requirements?

**Open Questions**:
- [ ] What is the target build time for base images?
- [ ] What is the target build time for app images using base?
- [ ] How much faster should builds be with base images vs without?
- [ ] What caching strategy should we use (Docker layer cache, GitHub Actions cache)?

### 10. Security and Maintenance

**Question**: How do we handle security updates?

**Open Questions**:
- [ ] How often should we rebuild base images for security patches?
- [ ] Should we scan base images for vulnerabilities?
- [ ] How do we notify when base images need updates?
- [ ] Should we pin base image versions in app Dockerfiles for security?

## Decisions Needed

### Immediate Decisions
1. [ ] **Base image scope**: What dependencies should be included?
2. [ ] **keepsake-services handling**: Exclude from base or include somehow?
3. [ ] **Build infrastructure**: GitHub-hosted vs self-hosted?
4. [ ] **Versioning strategy**: How to tag and version base images?

### Future Considerations
1. [ ] Multi-stage base images (dev vs prod)?
2. [ ] Base image variants for different use cases?
3. [ ] Automated dependency update detection?
4. [ ] Base image health checks and monitoring?

## Current Assumptions

1. ✅ Base images should contain dependencies but not application code
2. ✅ Base images should speed up application builds significantly
3. ✅ Base images should be stored in GHCR
4. ✅ Base images should be rebuilt when dependencies change
5. ⚠️ Base images exclude `keepsake-services` (needs confirmation)
6. ⚠️ Base images use GitHub-hosted runners (needs confirmation)

## Next Steps

1. Review and answer open questions above
2. Document decisions in this file
3. Update implementation based on decisions
4. Test base image builds and app image builds
5. Verify performance improvements

## Notes

- Base images are a performance optimization, not a requirement
- We can iterate on the approach based on actual usage
- Consider backward compatibility if base images change

