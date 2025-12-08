# Mermaid Diagram Review

## Overall Assessment
✅ **Excellent visualization** - Clearly shows the 3-layer architecture and build flow. Good separation of concerns.

## Strengths

1. **Clear Layer Visualization**: The Base → App → Test inheritance is well shown
2. **Runner Separation**: GitHub-hosted vs self-hosted distinction is clear
3. **Dual Stack Support**: Both FastAPI and Dagster stacks are represented
4. **Registry Structure**: GHCR organization is visible
5. **Consumer Perspective**: Shows how repos use the images

## Issues & Suggestions

### 1. Consumer Repo Flow (Lines 55-59)
**Current**: Shows repos pulling from app/test images
**Issue**: Repos should be building Docker images that inherit FROM base images, not just pulling

**Suggested Fix**:

```mermaid
KFastAPI -->|"build FROM keepsake-fastapi:latest"| FBaseReg
KFastAPI -->|"build FROM keepsake-fastapi-backend:tag"| FAppReg
KDagster -->|"build FROM keepsake-dagster:latest"| DBaseReg
KDagster -->|"build FROM keepsake-dagster-app:tag"| DAppReg
```

### 2. Missing Build Triggers
**Suggestion**: Add a section showing what triggers base image rebuilds:
- Dependency file changes (pyproject.toml, requirements.txt)
- Weekly cron schedule
- Manual workflow_dispatch

### 3. Missing Dependency Hash Flow
**Suggestion**: Show how dependency hashes are computed and used for tagging

### 4. Inheritance Chain Clarity
**Current**: Uses arrows (FBase --> FApp --> FTest)
**Suggestion**: Could be clearer that App images inherit FROM Base, Test images inherit FROM App

### 5. Tag Strategy
**Current**: Shows tags in registry but doesn't show the tagging strategy
**Suggestion**: Add a note about tag types: `latest`, `sha-{commit}`, `pyproject-sha256-{hash}`

## Recommended Improvements

1. **Add build trigger section** showing when base images rebuild
2. **Clarify consumer flow** - repos build images that inherit from base
3. **Add dependency hash computation** flow
4. **Show tag strategy** more explicitly
5. **Add performance targets** as annotations

## Technical Accuracy

✅ All relationships are correct:
- Base images built on GitHub-hosted ✓
- App/Test images built on self-hosted ✓
- Inheritance chain is correct ✓
- Registry structure matches requirements ✓

## Suggested Enhancements

Consider adding:
- A "Build Triggers" subgraph
- A "Tagging Strategy" section
- Performance annotations (< 2min base, < 45s app, < 20s test)
- Dependency hash computation flow
