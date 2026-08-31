---
title: Test and Build AI Workflow Flow
description: Flow description and timing details for the test-and-build-ai.yml reusable workflow.
category: development
---
# Test and Build AI Workflow Flow

This document describes the flow of the `test-and-build-ai.yml` reusable workflow, including the local-first build approach (like DEV) that avoids costly GHCR push cycles during PR iteration.

## Workflow Diagram

```mermaid
flowchart TD
    Start([Workflow Triggered]) --> EventType{Event Type?}
    
    EventType -->|pull_request| PRFlow[PR Event Flow]
    EventType -->|push to master| PushFlow[Push to Master Flow]
    EventType -->|workflow_dispatch| ManualFlow[Manual Trigger]
    
    %% PR Flow
    PRFlow --> PRTest[Test Job]
    PRTest --> PRSetup[Setup: Python, uv, PyPI config]
    PRSetup --> PRInstall[Install dependencies]
    PRInstall --> PRRunTests[Run tests with pytest]
    PRRunTests --> PRTestResult{Tests Pass?}
    PRTestResult -->|Yes| PRBuild[Build Job]
    PRTestResult -->|No| PRFail([❌ Workflow Failed])
    
    PRBuild --> PRDockerSetup[Setup Docker Buildx]
    PRDockerSetup --> PRLocalTag["Generate Local Tag: {image-name}:pr-{number}-{short_sha}"]
    PRLocalTag --> PRBuildImage[Build Docker Image Locally]
    PRBuildImage --> PRTagLocal["Tag Image Locally<br/>(No GHCR Push)"]
    PRTagLocal --> PRSuccess([✅ PR Image Built Locally<br/>~5-10 minutes])
    
    %% Push to Master Flow
    PushFlow --> PushTest[Test Job]
    PushTest --> PushSetup[Setup: Python, uv, PyPI config]
    PushSetup --> PushInstall[Install dependencies]
    PushInstall --> PushRunTests[Run tests with pytest]
    PushRunTests --> PushTestResult{Tests Pass?}
    PushTestResult -->|Yes| PushBuild[Build Job]
    PushTestResult -->|No| PushFail([❌ Workflow Failed])
    
    PushBuild --> PushDockerSetup[Setup Docker Buildx]
    PushDockerSetup --> PushFindLocalPR[Check for Local PR Image]
    PushFindLocalPR --> PRFound{"Local PR Image<br/>Exists?"}
    
    PRFound -->|Yes| RetagLocal["Retag Local PR Image<br/>{image-name}:sha-{short_sha}"]
    PRFound -->|No| BuildNew[Build New Image Locally]
    
    RetagLocal --> RetagSuccess(["✅ Image Retagged Locally<br/>(~seconds)"])
    
    BuildNew --> PushLocalTag["Generate Local Tag: {image-name}:sha-{short_sha}"]
    PushLocalTag --> PushBuildImage[Build Docker Image Locally]
    PushBuildImage --> PushTagLocal["Tag Image Locally<br/>(No GHCR Push)"]
    PushTagLocal --> BuildSuccess(["✅ Image Built Locally<br/>(~5-10 minutes)"])
    
    %% Helm Chart Update (only if helm_chart_path provided)
    RetagSuccess --> HelmCheck{helm_chart_path<br/>provided?}
    BuildSuccess --> HelmCheck
    HelmCheck -->|Yes| HelmUpdate[Update Helm Values Job]
    HelmCheck -->|No| EndNoHelm([✅ Workflow Complete])
    
    HelmUpdate --> HelmCheckout["Checkout dpk-infra<br/>(separate repo)"]
    HelmCheckout --> HelmUpdateFile["Update Helm values file<br/>with local image tag"]
    HelmUpdateFile --> HelmSetPullPolicy["Set pullPolicy: Never<br/>(local image)"]
    HelmSetPullPolicy --> HelmCommit["Create branch & commit<br/>ci/{service}-local-{sha}"]
    HelmCommit --> HelmPushBranch["Push branch to dpk-infra"]
    HelmPushBranch --> HelmCreatePR["📝 Create PR in dpk-infra<br/>(references local image)"]
    HelmCreatePR --> HelmPRSuccess(["✅ Helm Chart PR Created<br/>(test with local image)"])
    
    %% Promotion Flow (separate workflow)
    HelmPRSuccess --> PromoteCheck{Ready to<br/>Promote?}
    PromoteCheck -->|Yes| PromoteWorkflow["🚀 Promotion Workflow<br/>(workflow_dispatch)"]
    PromoteCheck -->|No| WaitForTest([⏳ Test in QA])
    
    PromoteWorkflow --> PromotePull["Pull Local Image"]
    PromotePull --> PromoteTag["Tag for GHCR<br/>ghcr.io/.../sha-{sha}"]
    PromoteTag --> PromotePush["🚀 Push to GHCR"]
    PromotePush --> PromoteUpdateHelm["Update Helm Chart<br/>to use GHCR image"]
    PromoteUpdateHelm --> PromoteSuccess(["✅ Promoted to GHCR<br/>(production ready)"])
    
    %% Manual Flow
    ManualFlow --> ManualTest[Test Job]
    ManualTest --> ManualBuild[Build Job]
    ManualBuild --> BuildNew
    
    style PRSuccess fill:#90EE90
    style RetagSuccess fill:#90EE90
    style BuildSuccess fill:#90EE90
    style HelmPRSuccess fill:#87CEEB
    style PRFail fill:#FFB6C1
    style PushFail fill:#FFB6C1
    style RetagSuccess stroke:#006400,stroke-width:3px
    style BuildSuccess stroke:#FF8C00,stroke-width:2px
    style HelmPRSuccess stroke:#0000CD,stroke-width:2px
    style PRPushImage fill:#FFE4B5
    style PushPushImage fill:#FFE4B5
    style PushRetagged fill:#FFE4B5
    style HelmCreatePR fill:#E0E0E0
```

## Flow Description

### PR Event Flow (Local-First)
1. **Test Job**: Runs on every PR (opened, synchronize, reopened)
   - Sets up Python and `uv`
   - Configures PyPI access
   - Installs dependencies
   - Runs pytest tests
   
2. **Build Job** (if tests pass):
   - Sets up Docker Buildx (no login - local build only)
   - Generates local tag: `{image-name}:pr-{number}-{short_sha}`
   - Builds Docker image locally
   - Tags image locally (no GHCR push)
   - **Time: ~5-10 minutes** (vs ~1 hour with GHCR push)
   - Workflow completes (no Helm chart updates for PRs)

### Push to Master Flow (Local-First)
1. **Test Job**: Runs on push to master
   - Same as PR flow - validates merged code

2. **Build Job** (if tests pass):
   - Sets up Docker Buildx (no login - local build only)
   - Checks for existing local PR image (`{image-name}:pr-{number}-{short_sha}`)
   - **If local PR image exists**:
     - Retags locally as `{image-name}:sha-{short_sha}`
     - Time saved: retag takes seconds vs full rebuild
   - **If local PR image doesn't exist**:
     - Builds image locally
     - Tags as `{image-name}:sha-{short_sha}`
   - **No GHCR push** - image stays local for testing
   - **Time: ~5-10 minutes** (vs ~1 hour with GHCR push)

3. **Update Helm Values Job** (if `helm_chart_path` provided):
   - **Runs asynchronously after build completes**
   - Checks out `dpk-infra` repository
   - Updates Helm values file with **local image tag** (no registry prefix)
   - Sets `pullPolicy: Never` (uses local image)
   - Creates branch: `ci/{service}-local-{sha}`
   - Commits changes
   - Pushes branch to `dpk-infra`
   - **📝 Creates PR in dpk-infra** (references local image)
   - PR can be merged to test in QA with local image
   - ArgoCD syncs when PR is merged (uses local image)

### Promotion Flow (v2 — `deploy_qa_v2: true`)

With `deploy_qa_v2: true`, promotion runs automatically on every master push via the `promote-ghcr` job, which calls the tier-1 `promote-local-to-ghcr.yml` helper:

1. Login to GHCR with PAT.
2. `docker pull {local_registry}/{image}:sha-{sha}`.
3. Tag + push `ghcr.io/{owner}/{image}:sha-{sha}` — **hard fail on error**.
4. Re-login GHCR; push `latest` + `{branch}` with `continue-on-error`.

A mutable-tag failure does not fail the job or block the Helm PR (the required `sha-{sha}` tag already succeeded). See `docs/deployment/qa-image-lifecycle.md` for the full per-profile dependency rules.

### Promotion Flow (legacy — `promote-image-to-ghcr.yml`)

> **Deprecated 2026-05-31.** This stub workflow exits 1 and must not be called. It was planned but never wired to a production caller. Use `deploy_qa_v2: true` with the tier-1 `promote-local-to-ghcr.yml` helper instead.

## Key Timing Points

### When Images Are Built (Local Only)
- **PR Flow**: Image built locally, tagged as `{image-name}:pr-{number}-{short_sha}`
- **Master Flow**: Image built locally, tagged as `{image-name}:sha-{short_sha}`
- **No GHCR push during build** - images stay local for fast iteration
- **Time: ~5-10 minutes** (vs ~1 hour with GHCR push)
- **Location**: Local Docker daemon on self-hosted runner (QA box)

### When Images Are Pushed to GHCR
- **Only during promotion** - separate workflow (`promote-image-to-ghcr.yml`)
- **Triggered manually** when ready to promote tested local image
- **Takes local image** and pushes to GHCR with proper tags
- **Time: ~2-5 minutes** (just push, no build)

### When Helm Chart PRs Are Created
- **On push to master** (if `helm_chart_path` provided)
- **References local image** (no registry prefix, `pullPolicy: Never`)
- **Runs after local build completes** (non-blocking)
- **Creates PR in `dpk-infra` repository** (not in source repo)
- **Lightweight operation** - PR creation avoids GitHub throttling
- **Async process** - Build workflow completes quickly, Helm update happens separately

## Benefits

- **⚡ Fast PR iteration**: Local builds take ~5-10 minutes (vs ~1 hour with GHCR push)
- **💰 Cost efficient**: No GHCR push overhead during development/testing
- **🔄 Same image**: QA tests the exact local image that gets promoted to GHCR
- **🚀 On-demand promotion**: Push to GHCR only when ready (manual trigger)
- **📝 Reviewable changes**: Helm chart updates via PR allow review before merge
- **🔒 Better GitOps**: Explicit promotion workflow provides audit trail
- **⚙️ Like DEV**: Same local-first pattern as DEV environment (consistent workflow)
- **🛡️ No throttling**: Local builds avoid GitHub API throttling issues

## Key Optimization Points

1. **Local-First Builds**: All images built locally (no GHCR push during iteration)
2. **PR Image Reuse**: On merge, workflow checks for existing local PR image
3. **Fast Retag**: Retagging takes seconds vs ~58 minutes for full rebuild
4. **On-Demand Promotion**: Push to GHCR only when ready (separate workflow)
5. **PR-based Helm Updates**: Creates PRs instead of direct push (avoids throttling)
6. **Async Helm Updates**: Helm chart PR creation doesn't block build completion
7. **Consistent with DEV**: Same local-first pattern as DEV environment

## v2 Opt-In (spec 0040)

Set `deploy_qa_v2: true` in your `workflow_call` to enable automatic promote + extracted Helm:

```yaml
jobs:
  ci:
    uses: dpkimball/dpk-ci/.github/workflows/test-and-build-ai.yml@master
    with:
      project_name: dpk-agent
      image_name: dpk-agent
      working_dir: .
      test_dir: tests/
      helm_chart_path: charts/langgraph/values-qa.yaml
      deploy_qa_v2: true
      # service_profile omitted: image_name dpk-agent auto-detects as app-single
    secrets: inherit
```

With v2 enabled, on master push:
- `promote-ghcr` → `promote-local-to-ghcr.yml` (tier 1)
- `update-helm-v2` → `update-helm-values-qa.yml` (tier 1)

After P2, consumers should switch to `deploy-qa.yml` directly (v2 on by default).

