# Test and Build AI Workflow Flow

This document describes the flow of the `test-and-build-ai.yml` reusable workflow, including the optimization to reuse PR images on merge and the PR-based Helm chart update mechanism.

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
    
    PRBuild --> PRDockerSetup[Setup Docker Buildx & Login]
    PRDockerSetup --> PRMetadata[Extract Metadata]
    PRMetadata --> PRTags["Generate PR Tags: pr-{number}-{short_sha}"]
    PRTags --> PRBuildImage[Build Docker Image]
    PRBuildImage --> PRPushImage["🚀 Push Image to GHCR<br/>Tags: pr-{number}-{short_sha}"]
    PRPushImage --> PRSuccess([✅ PR Image Built & Pushed])
    
    %% Push to Master Flow
    PushFlow --> PushTest[Test Job]
    PushTest --> PushSetup[Setup: Python, uv, PyPI config]
    PushSetup --> PushInstall[Install dependencies]
    PushInstall --> PushRunTests[Run tests with pytest]
    PushRunTests --> PushTestResult{Tests Pass?}
    PushTestResult -->|Yes| PushBuild[Build Job]
    PushTestResult -->|No| PushFail([❌ Workflow Failed])
    
    PushBuild --> PushDockerSetup[Setup Docker Buildx & Login]
    PushDockerSetup --> PushFindPR[Find Merged PR for SHA]
    PushFindPR --> PRFound{"PR Image Exists?"}
    
    PRFound -->|Yes| PullPRImage["Pull PR Image: pr-{number}-{short_sha}"]
    PRFound -->|No| BuildNew[Build New Image]
    
    PullPRImage --> PullSuccess{"Pull Successful?"}
    PullSuccess -->|Yes| RetagImage["Retag Image with master tags"]
    PullSuccess -->|No| BuildNew
    
    RetagImage --> PushRetagged["🚀 Push Retagged Images to GHCR<br/>Tags: sha-{short_sha}, master, latest"]
    PushRetagged --> RetagSuccess(["✅ Image Retagged & Pushed<br/>(~seconds)"])
    
    BuildNew --> PushMetadata[Extract Metadata]
    PushMetadata --> PushTags["Generate Master Tags"]
    PushTags --> PushBuildImage[Build Docker Image]
    PushBuildImage --> PushPushImage["🚀 Push Image to GHCR<br/>Tags: sha-{short_sha}, master, latest"]
    PushPushImage --> BuildSuccess(["✅ Image Built & Pushed<br/>(~58 minutes)"])
    
    %% Helm Chart Update (only on push to master with helm_chart_path)
    RetagSuccess --> HelmCheck{helm_chart_path<br/>provided?}
    BuildSuccess --> HelmCheck
    HelmCheck -->|Yes| HelmUpdate[Update Helm Values Job]
    HelmCheck -->|No| EndNoHelm([✅ Workflow Complete])
    
    HelmUpdate --> HelmCheckout["Checkout keepsake-infra<br/>(separate repo)"]
    HelmCheckout --> HelmUpdateFile["Update Helm values file<br/>with new SHA tag"]
    HelmUpdateFile --> HelmCommit["Create branch & commit<br/>ci/{service}-sha-{short_sha}"]
    HelmCommit --> HelmPushBranch["Push branch to keepsake-infra"]
    HelmPushBranch --> HelmCreatePR["📝 Create PR in keepsake-infra<br/>(lightweight, no throttling)"]
    HelmCreatePR --> HelmPRSuccess(["✅ Helm Chart PR Created<br/>(async, non-blocking)"])
    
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

### PR Event Flow
1. **Test Job**: Runs on every PR (opened, synchronize, reopened)
   - Sets up Python and `uv`
   - Configures PyPI access
   - Installs dependencies
   - Runs pytest tests
   
2. **Build Job** (if tests pass):
   - Sets up Docker Buildx
   - Logs into container registry
   - Extracts metadata and generates PR tags: `pr-{number}-{short_sha}`
   - Builds Docker image
   - **🚀 Pushes image to GHCR** with PR tags
   - Workflow completes (no Helm chart updates for PRs)

### Push to Master Flow (Optimized)
1. **Test Job**: Runs on push to master
   - Same as PR flow - validates merged code

2. **Build Job** (if tests pass):
   - Sets up Docker Buildx
   - Logs into container registry
   - Finds merged PR for current SHA using GitHub API
   - Attempts to pull existing PR image (`pr-{number}-{short_sha}`)
   - **If PR image exists**:
     - Pulls the PR image
     - Retags with master tags (`sha-{short_sha}`, `master`, `latest`)
     - **🚀 Pushes retagged images to GHCR**
     - Time saved: retag takes seconds vs full rebuild (~58 minutes)
   - **If PR image doesn't exist**:
     - Builds image normally
     - **🚀 Pushes image to GHCR** with master tags

3. **Update Helm Values Job** (if `helm_chart_path` provided):
   - **Runs asynchronously after build completes**
   - Checks out `keepsake-infra` repository
   - Updates Helm values file with new SHA tag
   - Creates branch: `ci/{service}-sha-{short_sha}`
   - Commits changes
   - Pushes branch to `keepsake-infra`
   - **📝 Creates PR in keepsake-infra** (lightweight, avoids throttling)
   - PR can be auto-merged or reviewed manually
   - ArgoCD syncs when PR is merged

## Key Timing Points

### When Images Are Pushed to GHCR
- **PR Flow**: Image pushed immediately after build completes
- **Master Flow**: Image pushed immediately after build/retag completes
- **Location**: GitHub Container Registry (GHCR)
- **Tags**: 
  - PR: `pr-{number}-{short_sha}`
  - Master: `sha-{short_sha}`, `master`, `latest`

### When Helm Chart PRs Are Created
- **Only on push to master** (not on PR events)
- **Only if `helm_chart_path` parameter is provided**
- **Runs after image push completes** (non-blocking)
- **Creates PR in `keepsake-infra` repository** (not in source repo)
- **Lightweight operation** - PR creation avoids GitHub throttling
- **Async process** - Build workflow completes, Helm update happens separately

## Benefits

- **Faster merges**: Reuses already-tested PR images instead of rebuilding
- **Same image**: Ensures production uses the exact image that passed PR tests
- **Fallback safe**: Still builds if PR image unavailable (direct push to master)
- **No throttling**: PR creation is lightweight vs direct push (avoids GitHub API throttling)
- **Reviewable changes**: Helm chart updates via PR allow review before merge
- **Better GitOps**: Explicit PRs provide audit trail and rollback capability
- **Non-blocking**: Build completes quickly, Helm update happens asynchronously

## Key Optimization Points

1. **PR Image Reuse**: On merge, workflow checks for existing PR image
2. **Fast Retag**: Retagging takes seconds vs ~58 minutes for full rebuild
3. **Automatic Detection**: Uses GitHub API to find merged PR automatically
4. **Graceful Fallback**: Builds normally if PR image not found
5. **PR-based Helm Updates**: Creates PRs instead of direct push (avoids throttling)
6. **Async Helm Updates**: Helm chart PR creation doesn't block build completion

