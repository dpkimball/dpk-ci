# Test and Build AI Workflow Flow

This document describes the flow of the `test-and-build-ai.yml` reusable workflow, including the optimization to reuse PR images on merge.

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
    PRBuildImage --> PRPushImage[Push Image with PR Tags]
    PRPushImage --> PRSuccess([✅ PR Image Built])
    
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
    
    RetagImage --> PushRetagged[Push Retagged Images]
    PushRetagged --> RetagSuccess(["✅ Image Retagged (~seconds)"])
    
    BuildNew --> PushMetadata[Extract Metadata]
    PushMetadata --> PushTags["Generate Master Tags"]
    PushTags --> PushBuildImage[Build Docker Image]
    PushBuildImage --> PushPushImage[Push Image with Master Tags]
    PushPushImage --> BuildSuccess(["✅ Image Built (~58 minutes)"])
    
    %% Manual Flow
    ManualFlow --> ManualTest[Test Job]
    ManualTest --> ManualBuild[Build Job]
    ManualBuild --> BuildNew
    
    style PRSuccess fill:#90EE90
    style RetagSuccess fill:#90EE90
    style BuildSuccess fill:#90EE90
    style PRFail fill:#FFB6C1
    style PushFail fill:#FFB6C1
    style RetagSuccess stroke:#006400,stroke-width:3px
    style BuildSuccess stroke:#FF8C00,stroke-width:2px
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
   - Pushes image with PR tags

### Push to Master Flow (Optimized)
1. **Test Job**: Runs on push to master
   - Same as PR flow - validates merged code

2. **Build Job** (if tests pass) - **Optimized**:
   - Sets up Docker Buildx
   - Logs into container registry
   - **NEW**: Finds merged PR for current SHA using `gh pr list`
   - **NEW**: Attempts to pull existing PR image (`pr-{number}-{short_sha}`)
   - **If PR image exists**:
     - Pulls the PR image
     - Retags with master tags (`sha-{short_sha}`, `master`, `latest`)
     - Pushes retagged images
     - **Time saved**: ~58 minutes (retag takes seconds vs full rebuild)
   - **If PR image doesn't exist**:
     - Builds new image normally
     - Pushes with master tags

## Benefits

- **Faster merges**: Reuses already-tested PR images instead of rebuilding
- **Same image**: Ensures production uses the exact image that passed PR tests
- **Fallback safe**: Still builds if PR image unavailable (direct push to master)
- **Applies to all repos**: This optimization benefits all repos using this reusable workflow

## Key Optimization Points

1. **PR Image Reuse**: On merge, workflow checks for existing PR image
2. **Fast Retag**: Retagging takes seconds vs ~58 minutes for full rebuild
3. **Automatic Detection**: Uses GitHub API to find merged PR automatically
4. **Graceful Fallback**: Builds normally if PR image not found

