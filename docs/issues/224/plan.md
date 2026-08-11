---
id: binder-desktop-release-ci-plan
title: Binder desktop multi-OS CI and release packaging — Implementation Plan
spec: codev/specs/binder-desktop-release-ci.md
github_issue: https://github.com/dpkimball/dpk-ci/issues/224
status: approved
created: 2026-08-11
updated: 2026-08-11
adversarial_review: docs/issues/224/adversarial-plan-review.md
---

# Implementation Plan: Binder desktop multi-OS CI + release packaging

**Spec:** [`codev/specs/binder-desktop-release-ci.md`](../../codev/specs/binder-desktop-release-ci.md) (approved)  
**Primary repo:** `dpkimball/dpk-ci` (reusable workflows)  
**Consumer repo:** `dpkimball/binder` (thin triggers + `ci/package-*` + pins)

Locked defaults from open questions:

| Question | Decision |
|---|---|
| Windows arch (v1) | `x86_64-pc-windows-msvc` |
| Linux package | AppImage |
| macOS PR/release | `macos-14` + `aarch64-apple-darwin` only |
| Sibling/plugin pins | Phase 2 first cut: resolve-at-start + record; harden with `ci/release-pins.toml` before habitual releases |

Work in order: Phase 1 (PR matrix) → Phase 2 (packages + smoke + draft release) → Phase 3 (signing, separate issue).

---

## Repo / PR sequence

| PR | Repo | Scope |
|---|---|---|
| A | `dpk-ci` | Spec + this plan (docs); then Phase 1 workflow `binder-ci-matrix.yml` (or extend `binder-ci.yml`) |
| B | `binder` | Call matrix from `ci.yml`; pass secrets |
| C | `dpk-ci` | `binder-desktop-release.yml` aggregator + per-OS package jobs |
| D | `binder` | `release-desktop.yml`, `ci/package-*.{sh,ps1}`, smoke helpers, optional `build.rs` version metadata, `ci/release-pins.toml` |

Keep existing `product-ci` full `make b` + boundary-check jobs; matrix is **additive**.

---

## Phase 1 — PR multi-OS build proof

### 1.1 New reusable workflow: `binder-ci-matrix.yml` (dpk-ci)

Prefer a **separate** workflow file (keep current `binder-ci.yml` intact for product-ci depth) called from binder in parallel:

```yaml
# binder/.github/workflows/ci.yml (conceptual)
jobs:
  ci:
    uses: dpkimball/dpk-ci/.github/workflows/binder-ci.yml@master
    secrets: inherit
  ci-matrix:
    uses: dpkimball/dpk-ci/.github/workflows/binder-ci-matrix.yml@master
    secrets: inherit
```

**Matrix job** (`fail-fast: false`):

| Include | `runs-on` | Target | Commands |
|---|---|---|---|
| macos-aarch64 | `macos-14` | `aarch64-apple-darwin` | rustup target; `cargo build --release -p binder-app --target …`; `cargo test -p binder-app --target …` (or workspace subset if tests need host) |
| windows-x86_64 | `windows-latest` | `x86_64-pc-windows-msvc` | same pattern |
| linux-x86_64 | `ubuntu-latest` | `x86_64-unknown-linux-gnu` | same pattern |

**Steps (each matrix cell):**

1. Checkout binder → `binder/`, bindb → `bindb/`, dpk2 → `dpk2/` (PAT when present)  
2. `dtolnay/rust-toolchain` from `binder/rust-toolchain.toml` + target  
3. Cache (Swatinem/rust-cache or actions/cache) keyed by `os` + `Cargo.lock` hash + target  
4. Always run `bash ci/install-plugins.sh` (workflow already checked out bindb/dpk2; stubs cover health plugins when PAT cannot clone)  
5. Log `rustc -vV` and **`echo "ASSERT_TRIPLE=$TRIPLE"`**; on macos-14 for `aarch64-apple-darwin`, fail if host is not aarch64  
6. **Permissions:** matrix workflow needs `contents: read` only  
7. Build + test as above  
8. On failure: job fails; other OS continue (`fail-fast: false`)

**Plugin dependency for matrix (normative for Phase 1):** Use the same checkout + `install-plugins.sh` path as `binder-ci.yml`. Document stubs-vs-live clones in the PR if PAT is missing on hosted runners.

**Do not** upload DMG/EXE in Phase 1.

### 1.1a Concurrent workflow merge gate

binder `ci.yml` must treat **both** `ci` and `ci-matrix` as required checks (GitHub branch protection / existing required status names). After adding `ci-matrix`, update required checks so merge cannot skip Windows/macOS. Document the exact check names in the binder PR description.

### 1.2 binder consumer

Update `.github/workflows/ci.yml` to call `binder-ci-matrix.yml@master` (or `@<sha>` until dpk-ci merges — use `@master` after PR A merges; until then binder PR B can temporarily point at the dpk-ci feature branch SHA with a follow-up to retarget master).

**Exit criterion:** Open a binder PR that breaks Windows compile → Windows matrix red; macOS/Linux still report.

### 1.3 Docs

- `dpk-ci/docs/reusable-workflows.md`: document `binder-ci-matrix.yml`  
- Short note in binder README under Build / CI  

---

## Phase 2 — Unsigned release packages

### 2.1 Package script contract (binder)

Implement:

| Script | Role |
|---|---|
| `ci/package-macos.sh` | Build (if not prebuilt) → `.app` → DMG `Binder-$VERSION-macos-aarch64.dmg` |
| `ci/package-windows.ps1` | Produce `Binder-$VERSION-windows-x86_64.exe` (portable exe zip renamed/installer — prefer single `.exe` binary named per pattern if full installer deferred; document) |
| `ci/package-linux.sh` | AppImage `Binder-$VERSION-linux-x86_64.AppImage` |

**Env inputs:** `VERSION`, `OUT_DIR`, `WORKSPACE_ROOT` (default cwd)  
**Also accept optional:** `RUST_TARGET_TRIPLE`, `BIN_PATH` (prebuilt binary from CI to avoid double-build)

**Outputs:**

- `$OUT_DIR/artifact-path.txt` — absolute or workspace-relative path to the one artifact  
- `$OUT_DIR/package-meta.json`:

```json
{
  "name": "Binder-0.8.2-macos-aarch64.dmg",
  "path": "...",
  "arch": "aarch64",
  "rust_target_triple": "aarch64-apple-darwin",
  "bytes": 123,
  "sha256": "..."
}
```

Exit non-zero on any failure.

### 2.2 Smoke scripts (binder)

| Script | Behavior |
|---|---|
| `ci/smoke-macos.sh <dmg>` | `hdiutil attach`; find `Binder.app`; `open`/`launch` under CI; wait for process/window ready (timeout T1); kill app; `hdiutil detach`; fail if crash-before-ready |
| `ci/smoke-windows.ps1 <exe>` | Start-Process; wait for process; Stop-Process; fail if never started |
| `ci/smoke-linux.sh <AppImage>` | `chmod +x`; launch background; assert PID; kill |

GUI rule: **start → healthy → CI terminate** (never require self-exit).

### 2.3 In-app metadata (binder)

- `binder-app/build.rs` (or vergen): embed `BINDER_VERSION`, `BINDER_GIT_SHA`, `BINDER_BUILD_DATE_UTC` from env  
- CI sets env before `cargo build`  
- `--version` and/or About string prints them  

### 2.4 Pins file (binder)

Add `ci/release-pins.toml` (even if initially filled by a script at release start for cut 1):

```toml
# Prefer commit SHAs. Update on release.
bindb = "<sha>"
dpk2 = "<sha>"
[plugins]
story-binder = "<sha>"
# ...
```

Phase 2 first cut may generate this file in CI and upload it in the manifest; before habitual public releases, commit pins on the release tag.

### 2.5 Reusable release workflow: `binder-desktop-release.yml` (dpk-ci)

**Inputs:** `version` (optional for dispatch), `binder_ref` (default triggering ref)

**Secrets:** `PAT_WORKFLOWGITACTION`, `GITHUB_TOKEN` (contents write on binder)

**Jobs:**

1. **`prepare`** (ubuntu-latest)  
   - Resolve version from tag / input  
   - Resolve/write pin SHAs into artifact `pins.json`  
   - Output `version`, `binder_sha`

2. **`package-macos`** (`macos-14`, needs: prepare)  
   - Checkout binder @ tag/sha, siblings @ pins  
   - Verify clean tree  
   - Toolchain + cache + target `aarch64-apple-darwin`  
   - Build with metadata env  
   - `ci/package-macos.sh`  
   - `ci/smoke-macos.sh`  
   - Upload artifact `pkg-macos` (installer + `package-meta.json`)

3. **`package-windows`** (`windows-latest`) — same pattern, `x86_64-pc-windows-msvc`

4. **`package-linux`** (`ubuntu-latest`) — same pattern, `x86_64-unknown-linux-gnu`

5. **`publish`** (needs: all package-* success)  
   - Download all `pkg-*`  
   - Merge metas → `SHA256SUMS` + `build-manifest.json`  
   - **`dpk_ci_commit`:** binder consumer MUST pass input `dpk_ci_sha` (the commit of dpk-ci that contains the called workflow). Implementation: `uses: …/binder-desktop-release.yml@<sha>` and pass that same sha as `with.dpk_ci_sha`, **or** checkout dpk-ci in prepare and record `github.sha` when the workflow runs **in** dpk-ci (preferred: release workflow lives in dpk-ci and is `workflow_call`d — then `github.repository` is binder but the workflow definition SHA is available via `github.workflow_sha` / document Actions context field used). **Plan rule:** `build-manifest.json` field `dpk_ci_commit` MUST be the git SHA of the dpk-ci workflow file revision actually executed, not binder’s SHA.  
   - Ensure draft Release for tag exists (`gh release create --draft` or API). **Idempotent:** if draft already exists for tag, reuse it.  
   - For each asset: if same name exists on draft, **delete then upload** (idempotent replace)  
   - Upload installers + `SHA256SUMS` + `build-manifest.json`  
   - Write release notes body (unsigned warning + provenance + verify instructions)  
   - `gh release edit --draft=false` only after all uploads OK  
   - **Race:** only one `publish` job; package jobs never publish  

**Headless display (Linux smoke):** On `ubuntu-latest`, install/use `xvfb-run` (or equivalent) around AppImage launch so process can start without a physical display. Document in `smoke-linux.sh`.

**Windows EXE naming (v1 cut):** If a full installer is not ready, ship a **zip** containing `Binder.exe` named `Binder-$VERSION-windows-x86_64.zip` **or** rename the release binary to `Binder-$VERSION-windows-x86_64.exe` (single-file portable). Spec’s `.exe` pattern preferred; if zip is used temporarily, update Release notes and treat follow-on installer as Phase 2b — do not silently ship `binder-app.exe` under a misleading installer name.

If any `package-*` fails: `publish` skipped; draft may remain from a prior partial attempt — OK. Re-run failed jobs only.

**Matrix note:** package jobs are separate named jobs (not a single matrix) so `publish` can `needs: [package-macos, package-windows, package-linux]` cleanly.

### 2.6 Consumer: `binder/.github/workflows/release-desktop.yml`

```yaml
on:
  push:
    tags: ["v*"]
  workflow_dispatch:
    inputs:
      version: { required: false, type: string }

permissions:
  contents: write

jobs:
  release:
    uses: dpkimball/dpk-ci/.github/workflows/binder-desktop-release.yml@master
    with:
      # pass version / dpk_ci identity as needed
    secrets: inherit
```

### 2.7 Docs

- Update `reusable-workflows.md`  
- binder README: Install from Releases; `shasum -a 256 -c SHA256SUMS`  
- Release notes template in workflow  

**Exit criterion:** Tag `v0.x.y` → published Release with 3 installers + hashes + manifest; Windows slate launches from artifact.

---

## Phase 3 — Signing (out of this plan’s coding; follow-on issue)

- Notarize macOS DMG without changing layout  
- Authenticode Windows  
- Optional `SHA256SUMS.sig`  
- Same smoke after signing  

---

## Implementation notes checklist (from approved spec)

- [ ] macOS jobs use `macos-14` + explicit aarch64 target  
- [ ] `package-meta.json` / manifest include `rust_target_triple`  
- [ ] Smoke: start → healthy → CI kill  
- [ ] `SHA256SUMS` only in `publish` job  
- [ ] Draft asset replace idempotent  
- [ ] Pin file path `ci/release-pins.toml` before habitual releases  

---

## Test / verification plan

| Check | How |
|---|---|
| Phase 1 matrix | PR with intentional Windows break → Windows red, others report |
| Package scripts local | Run on Mac for DMG smoke; Linux for AppImage if available |
| Publish dry-run | `workflow_dispatch` with draft-only flag if added; or tag on throwaway |
| Idempotent upload | Re-run one package job; asset count unchanged for that name |
| Manifest | Download Release; confirm sibling SHAs + triples + lock hash |

---

## Risks

| Risk | Mitigation |
|---|---|
| Hosted macOS/Windows slow without cache | Mandatory rust-cache keys |
| binder-app needs plugins/GPU libs on headless | Phase 1: stubs/plugins if required; Phase 2 smoke: process-alive after N seconds; Linux `xvfb-run`; window assert optional enhancement |
| PAT missing for private siblings | Fail release prepare clearly; PR matrix may use github.token for public |
| AppImage tooling missing on runner | Install linuxdeploy in package-linux.sh |
| Windows SmartScreen | Document unsigned; Phase 3 signs |
| Branch protection not updated | Phase 1 binder PR documents new required check names |
| Misleading `.exe` that is not an installer | Portable binary OK if named honestly; notes say portable vs installer |

---

## Done criteria (this plan)

- [ ] Phase 1 merged (dpk-ci + binder) and green on a binder PR  
- [ ] Phase 2 merged; one tagged Release demonstrates full artifact set  
- [ ] Spec issue #224 updated with Shipped vs Remaining (Phase 3 remaining); leave Open until Phase 2 exit criterion  

Do **not** close #224 on Phase 1 alone.
