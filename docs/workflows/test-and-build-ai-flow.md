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
    
    HelmUpdate --> HelmCheckout["Checkout keepsake-infra<br/>(separate repo)"]
    HelmCheckout --> HelmUpdateFile["Update Helm values file<br/>with local image tag"]
    HelmUpdateFile --> HelmSetPullPolicy["Set pullPolicy: Never<br/>(local image)"]
    HelmSetPullPolicy --> HelmCommit["Create branch & commit<br/>ci/{service}-local-{sha}"]
    HelmCommit --> HelmPushBranch["Push branch to keepsake-infra"]
    HelmPushBranch --> HelmCreatePR["📝 Create PR in keepsake-infra<br/>(references local image)"]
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
   - Checks out `keepsake-infra` repository
   - Updates Helm values file with **local image tag** (no registry prefix)
   - Sets `pullPolicy: Never` (uses local image)
   - Creates branch: `ci/{service}-local-{sha}`
   - Commits changes
   - Pushes branch to `keepsake-infra`
   - **📝 Creates PR in keepsake-infra** (references local image)
   - PR can be merged to test in QA with local image
   - ArgoCD syncs when PR is merged (uses local image)

### Promotion Flow (Separate Workflow)
When ready to promote local image to GHCR:

1. **Trigger Promotion Workflow** (`promote-image-to-ghcr.yml`):
   - Can be triggered via `workflow_dispatch` or PR comment
   - Takes local image tag as input (e.g., `text-decipher:sha-abc1234`)

2. **Promotion Steps**:
   - Verifies local image exists
   - Logs into GHCR
   - Tags local image with GHCR tags: `ghcr.io/.../sha-{sha}`, `latest`
   - **🚀 Pushes to GHCR**
   - Updates Helm chart to use GHCR image (if `helm_chart_path` provided)
   - Sets `pullPolicy: Always` for GHCR images
   - Creates PR in `keepsake-infra` with GHCR image reference
   - ArgoCD syncs when PR is merged (uses GHCR image)

## Key Timing Points

### When Images Are Built (Local Only)
- **PR Flow**: Image built locally, tagged as `{image-name}:pr-{number}-{short_sha}`
- **Master Flow**: Image built locally, tagged as `{image-name}:sha-{short_sha}`
- **No GHCR push during build** - images stay local for fast iteration
- **Time: ~5-10 minutes** (vs ~1 hour with GHCR push)
- **Location**: Local Docker daemon on self-hosted runner (QA box)

### When Images Are Pushed to GHCR

- **Dagster media (decipher):** **Not automated on merge.** QA uses local registry only (`localhost:30500` in keepsake-infra `values-qa.yaml`).
- **Planned but unused:** `promote-image-to-ghcr.yml` was meant as a manual second step — **deprecated** (no production caller). See [qa-image-lifecycle.md](../deployment/qa-image-lifecycle.md).
- **Langgraph:** GHCR push is inline in `keepsake-brain/.github/workflows/ci.yml` after local build (exception).
- **Keepsake / Foreman apps:** `build-qa-images-blue-green.yml` pushes to GHCR on merge (`qa-blue-{sha}`).

### When Helm Chart PRs Are Created
- **On push to master** (if `helm_chart_path` provided)
- **References local image** (no registry prefix, `pullPolicy: Never`)
- **Runs after local build completes** (non-blocking)
- **Creates PR in `keepsake-infra` repository** (not in source repo)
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

## Promotion Workflow (deprecated)

> **`promote-image-to-ghcr.yml` is deprecated (2026-05-31).** No repo calls it. Media QA stays on local registry; GHCR after local was design intent only. See [qa-image-lifecycle.md](../deployment/qa-image-lifecycle.md).

Do **not** wire new workflows to `promote-image-to-ghcr.yml`. When a unified promote step exists, it will replace this file.

<!-- Historical example (do not use):

```yaml
jobs:
  promote:
    uses: dpkimball/keepsake-images/.github/workflows/promote-image-to-ghcr.yml@master
    with:
      image_name: "text-decipher"
      local_image_tag: "text-decipher:sha-abc1234"
      helm_chart_path: "charts/dagster-text-decipher/values-qa.yaml"
    secrets:
      PAT_WORKFLOWGITACTION: ${{ secrets.PAT_WORKFLOWGITACTION }}
```

-->

