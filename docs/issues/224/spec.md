---
id: binder-desktop-release-ci
title: Binder desktop multi-OS CI and release packaging
status: approved
created: 2026-08-11
updated: 2026-08-11
owner: dpk-ci
github_issue: https://github.com/dpkimball/dpk-ci/issues/224
related:
  - https://github.com/dpkimball/binder
  - https://github.com/dpkimball/binder/issues/17
  - .github/workflows/binder-ci.yml
  - docs/reusable-workflows.md
review_disposition: approved (2026-08-11) — prior minor changes closed; see §Implementation notes (non-blocking)
---

# Binder desktop multi-OS CI and release packaging

## Purpose

Define how **dpk-ci** produces verifiable multi-OS builds and installable Binder desktop artifacts so a Windows slate (and macOS / Linux hosts) can install Binder from CI/CD — not from an engineer’s laptop.

**Home of the work:** reusable workflows and docs live in **`dpkimball/dpk-ci`**. Thin consumer workflows and any packaging scripts that are Binder-specific may live in **`dpkimball/binder`**, calling dpk-ci via `workflow_call`.

This matches the existing pattern: `binder/.github/workflows/ci.yml` → `dpk-ci/.github/workflows/binder-ci.yml`.

## Problem

| Today | Gap |
|---|---|
| `binder-ci.yml` runs on self-hosted `product-ci` (Linux) | Does not prove Windows or macOS compile |
| No packaging jobs | No DMG / EXE / AppImage (or deb) artifacts |
| Local `cargo build -p binder-app` on macOS works | Cannot feed a Windows slate install |
| No GitHub Release assets for Binder desktop | No canonical download URL |

## Goals

1. **PR / push CI:** Binder builds and tests on **macOS, Windows, and Linux** (fail the PR if any OS fails; matrix reports all OS results).
2. **Release CI:** On version tag (and optional `workflow_dispatch`), produce installable artifacts, integrity hashes, a build manifest, and attach them to a **GitHub Release** on `dpkimball/binder`.
3. **Cadence:** Do **not** build signed installers on every PR. PR = compile+test (+ optional unsigned smoke binary). Release/tag = packaged installers + smoke + hashes.
4. **Reproducibility:** Every release records pinned sibling revisions and toolchain identity so installs can be debugged months later.

## Non-goals (v1)

- Apple Developer notarization / stapling (Phase 3)
- Windows Authenticode signing (Phase 3)
- Auto-update channel (Sparkle / WinSparkle / etc.)
- Microsoft Store / Mac App Store submission
- Shipping billing Cloud backend installers (unrelated; binder-cloud remains container/Helm)

## Architecture

```
binder/.github/workflows/ci.yml
        │ workflow_call
        ▼
dpk-ci  binder-ci.yml          ← extend: OS matrix for build/test
        (product-ci Linux may remain for heavy workspace + plugins)

binder/.github/workflows/release-desktop.yml
        │ workflow_call
        ▼
dpk-ci  binder-desktop-release.yml
        ├── job: macos-dmg      (runs-on: macos-latest or macos-14)
        ├── job: windows-exe    (runs-on: windows-latest)
        └── job: linux-package  (runs-on: ubuntu-latest or product-ci)
                │  each: package → smoke → hash
                ▼
        Draft GitHub Release (published only when all platforms succeed)
        + build-manifest.json + SHA256SUMS
```

| Layer | Repo | Responsibility |
|---|---|---|
| Tier-2 reusable workflows | **dpk-ci** | Checkout siblings, rust toolchain, build, invoke package scripts, smoke, hashes, draft/publish Release |
| Tier-3 consumer | **binder** | Thin triggers (`pull_request` / `push` / `tag` / `workflow_dispatch`) |
| Packaging helpers | **binder** `ci/` | DMG / Windows installer / Linux AppImage via stable script contract |

## Runner strategy

| Job | Runner | Why |
|---|---|---|
| Existing Linux workspace test + boundary-check | `product-ci` (self-hosted) | Already wired; plugins + bindb/dpk2 checkouts; keep for depth |
| macOS build/test (PR) | GitHub-hosted **`macos-14`** (Apple Silicon) for aarch64 PR proof; do **not** assume `macos-latest` ≡ aarch64 | Pin runner image + `cargo build --target aarch64-apple-darwin` (or host triple verified in job log) |
| Windows build/test (PR) | GitHub-hosted `windows-latest` | Needs MSVC; cannot cross-compile reliably from Linux/Mac CI |
| Linux package (release) | `ubuntu-latest` or `product-ci` | AppImage tooling |
| macOS DMG (release) | GitHub-hosted **`macos-14`** (aarch64) unless an explicit x86_64 job is added | Enforce arch via runner + target, not label folklore |
| Windows EXE (release) | GitHub-hosted Windows | MSVC |

**Do not** require self-hosted Mac/Windows runners for v1.

## Sibling checkouts and release reproducibility (normative)

Release and matrix jobs MUST checkout (same pattern as current `binder-ci.yml`):

- `dpkimball/binder` (workspace root for the job)
- `dpkimball/bindb` → `../bindb`
- `dpkimball/dpk2` → `../dpk2`
- Plugins via `binder/ci/install-plugins.sh` when `PAT_WORKFLOWGITACTION` is available

Token: `secrets.PAT_WORKFLOWGITACTION` (optional fall back to `github.token` where public).

### Release pin rules

For **tag/release** builds the workflow MUST:

1. Treat the binder **tag as immutable** (build the commit the tag points at; do not move tags in the same release run).
2. Require a **clean** binder workspace after checkout (no unexpected dirty files before package).
3. **Pin** every sibling checkout to an intended revision:
   - Prefer versions recorded in binder’s lock/pin file if one exists (e.g. `ci/release-pins.toml` or documented SHAs in the tag commit).
   - Otherwise pin siblings to the SHAs resolved at release start and **record them** (do not float to `master` mid-job).
4. Emit **`build-manifest.json`** (uploaded as a Release asset and summarized in release notes) containing at least:

```json
{
  "binder_tag": "v0.8.2",
  "binder_commit": "...",
  "bindb_commit": "...",
  "dpk2_commit": "...",
  "dpk_ci_commit": "...",
  "plugin_revisions": { "story-binder": "...", "memory-binder": "..." },
  "rustc_version": "...",
  "cargo_lock_sha256": "...",
  "build_date_utc": "2026-08-11T16:00:00Z",
  "workflow_run_id": "123456789",
  "workflow_url": "https://github.com/dpkimball/binder/actions/runs/123456789",
  "artifacts": [
    {
      "name": "Binder-0.8.2-macos-aarch64.dmg",
      "rust_target_triple": "aarch64-apple-darwin",
      "sha256": "..."
    }
  ]
}
```

Each artifact entry MUST include the **Rust target triple** used to build it (e.g. `aarch64-apple-darwin`, `x86_64-pc-windows-msvc`, `x86_64-unknown-linux-gnu`), not only a short arch label.

This manifest is the primary debug aid when an install misbehaves months later. Do **not** rely solely on GitHub UI metadata.

**Plugin pinning:** Resolving plugin SHAs at release-start is acceptable for the first Phase 2 cut. Before ongoing distributed releases, prefer a **committed pin file** in binder (e.g. `ci/release-pins.toml`) over floating plugin heads — treat that as a Phase 2 hardening requirement, not a Phase 0 blocker.

## Artifacts (v1)

**Arch naming convention:** use Rust target triples’ CPU names consistently — `aarch64`, `x86_64` (not mixed `x64` / `amd64` in filenames).

| Platform | Artifact name (pattern) | Contents |
|---|---|---|
| macOS | `Binder-{version}-macos-aarch64.dmg` | `.app` inside DMG; `x86_64` optional follow-on |
| Windows | `Binder-{version}-windows-x86_64.exe` | Installer or portable exe; `aarch64` optional if WoA slate confirmed |
| Linux | `Binder-{version}-linux-x86_64.AppImage` | Single-file runnable; `.deb` alternative only if AppImage blocked |

`{version}` = git tag without leading `v`, or `0.0.0-sha.{short}` for dispatch builds.

### Artifact integrity

Every Release MUST publish:

| File | Purpose |
|---|---|
| `SHA256SUMS` | SHA-256 of each installer / AppImage / DMG in the release |
| `build-manifest.json` | Pins + provenance (above) |
| `SHA256SUMS.sig` | **Phase 3** (optional); not required for unsigned v1 |

Release notes MUST link or embed how to verify (`shasum -a 256 -c SHA256SUMS`). Hashes matter **more** before code signing exists.

### Release provenance (in notes + manifest)

Each Release notes body and `build-manifest.json` MUST include:

- build date (UTC)
- workflow run id
- workflow URL
- git tag
- binder git commit

### In-app installer metadata

The packaged application SHOULD expose (About dialog and/or `--version`):

- Version  
- Git SHA (binder)  
- Build date (UTC)  

Support requests become dramatically easier. Wire via `env!("VERGEN_*")` / build.rs or equivalent at compile time from CI env.

### v1 signing

- **Unsigned** artifacts are acceptable for **internal** slate/dev installs.
- Release notes MUST say “unsigned — Gatekeeper / SmartScreen warnings expected.”
- Phase 3: Apple notarization + Windows Authenticode.
- **Unsigned artifacts must never change packaging layout compared to signed artifacts.** Signing wraps the existing pipeline; it does not replace package shape or entrypoints.

## Package script contract (normative)

Stable entrypoints in **binder** (dpk-ci must not hard-code packaging internals):

```text
ci/package-macos.sh
ci/package-linux.sh
ci/package-windows.ps1
```

### Inputs (env or flags — pick one style and document in scripts)

| Input | Meaning |
|---|---|
| `VERSION` | Version string for artifact names |
| `OUT_DIR` | Directory to write artifacts into |
| `WORKSPACE_ROOT` | Binder repo root (default: cwd) |

### Outputs (required)

| Output | Meaning |
|---|---|
| Exact artifact path | Printed and written to `$OUT_DIR/artifact-path.txt` (single line) |
| Metadata JSON | `$OUT_DIR/package-meta.json` (name, path, arch, bytes, sha256 of that artifact) |
| Exit code | `0` success; non-zero fail (no partial silent success) |

dpk-ci reads `artifact-path.txt` / `package-meta.json` only — implementation (hdiutil, NSIS, linuxdeploy) stays Binder-private.

## Package smoke tests (normative)

**Packaging success is not enough.** Every packaged artifact MUST pass a smoke step in the same job before upload.

| OS | Smoke (minimum) |
|---|---|
| macOS | Attach/mount DMG; launch `Binder.app` under CI control; assert healthy startup (process running and/or window/ready signal); **then terminate the app** (do not require the GUI to self-exit); unmount |
| Windows | Install or unpack; launch `Binder.exe` under CI control; assert process started; **then terminate**; uninstall/cleanup if installer used |
| Linux | `chmod +x` AppImage; launch under CI control; assert process started; **then terminate** |

**GUI timeout semantics:** “Launch and exit within timeout” alone is wrong for a desktop app that stays open. Smoke MUST: start → verify healthy → **CI kills/quits** the process. Treat unexpected crash-before-ready as failure; treat “still running at timeout before kill” as success only after healthy-start was observed.

Smoke MUST catch common **runtime** packaging failures, not only compile success:

- missing DLL / dylib  
- missing icon / `Info.plist` / resources  
- missing VC++ runtime (document redistributable requirement if not bundled)  
- obvious GPU/lib load failure that prevents process start  

Exact automation (AppleScript, PowerShell `Start-Process`, `timeout` + AppImage) is implementation detail; **fail the job** if smoke fails.

## PR vs Release behavior

### A. Pull request / push to default branch

**Workflow:** extend `binder-ci.yml` (or add `binder-ci-matrix.yml` called alongside).

| Check | Required |
|---|---|
| `cargo fmt --check` | Keep on one job (Linux product-ci OK) |
| `cargo clippy` / `cargo test` / `cargo build --release -p binder-app` | **Per OS** in matrix (macos, windows, ubuntu) |
| Full `make b` workspace + plugins | Keep on `product-ci` Linux (may stay single-OS) |
| Boundary-check plugins | Keep on `product-ci` |
| Upload DMG/EXE | **No** (optional: upload unsigned `binder-app` binary as workflow artifact for smoke only, retention ≤ 7 days) |

**Matrix failure strategy:** `fail-fast: false` so one OS failure still runs and reports the other platforms.

Matrix jobs may use a **narrower** build (`-p binder-app` + deps) if full `--workspace` is too slow on hosted runners; document the command in the workflow. Linux `product-ci` remains the source of truth for full workspace.

### Build caching (PR + Release)

Hosted runners MUST use caching (or document why not):

- Rust toolchain cache (e.g. `dtolnay/rust-toolchain` + cache action)
- Cargo registry cache
- Cargo `target/` cache  

**Per operating system** (separate cache keys including OS + `Cargo.lock` hash). Without this, matrix CI becomes painfully slow.

### B. Release (tag `v*` or workflow_dispatch)

**New workflow:** `dpk-ci/.github/workflows/binder-desktop-release.yml`

Per OS job:

1. Checkout pinned siblings; emit per-OS `package-meta.json` (includes `rust_target_triple`, sha256 of that artifact)  
2. Build release binary for the explicit target triple  
3. Run package script (contract above)  
4. Run package smoke test (start → healthy → CI terminate)  
5. Upload job artifact(s) + `package-meta.json` to the workflow  

**Do not** have multiple OS jobs append to a shared `SHA256SUMS` file. Each job emits its own metadata; the aggregator constructs the final checksum file.

**Aggregator / publish job:**

6. Create or update a **draft** GitHub Release for the tag (idempotent — see below)  
7. Merge all `package-meta.json` → write final `SHA256SUMS` + `build-manifest.json`  
8. Upload/replace Release assets for this version  
9. **Publish (undraft) only when every platform job succeeded**  
10. If any platform fails: leave Release **draft**; re-run failed jobs only; do not publish partial public releases  

**Partial failure policy (normative):** Draft until all platforms succeed. No public partial asset sets for a version tag.

**Idempotent draft assets (normative):** Re-running a failed OS job against an existing draft Release MUST **replace** assets for the same version/name (delete-or-overwrite same filename), not accumulate duplicates. Aggregator rebuilds `SHA256SUMS` / `build-manifest.json` from the latest successful per-OS metas each publish attempt.

Consumer: `binder/.github/workflows/release-desktop.yml` with:

```yaml
on:
  push:
    tags: ["v*"]
  workflow_dispatch:
    inputs:
      version:
        description: "Version label for untagged dispatch builds"
        required: false
```

## Packaging approach (v1 decisions)

| OS | Approach | Notes |
|---|---|---|
| macOS | Build `binder-app`, assemble `Binder.app` (binary + Info.plist + icon), `hdiutil create` DMG | Dock icon cfg’d macOS-only |
| Windows | `cargo build --release -p binder-app`; `.exe` installer or portable exe | Bundle or document VC++ redist |
| Linux | AppImage via `linuxdeploy` / `cargo-packager` / scripted appdir | Document GPU/deps in release notes |

## Phased rollout

### Phase 0 — Spec (this issue)

- [x] Spec + GitHub issue in dpk-ci  
- [x] Minor-change review incorporated  
- [x] **APPROVED** with non-blocking implementation notes (§ below)  
- [ ] Architect/Developer ledger on the GitHub issue (optional formal checkboxes)  

### Phase 1 — PR matrix (build proof)

- Add macOS (`macos-14` / aarch64) + Windows (+ Ubuntu if not covered) **build/test** jobs; `fail-fast: false`; cargo caches  
- Verify target triple in job logs / build-manifest fields when packaging lands  
- Binder consumer stays thin; no packaging yet  
- Exit criterion: a binder PR goes red if Windows build fails; other OS results still visible  

### Phase 2 — Unsigned release packages

- Add `binder-desktop-release.yml` + binder `release-desktop.yml`  
- Implement package scripts + smoke (CI-terminated GUI) + aggregator `SHA256SUMS` + `build-manifest.json` (with target triples)  
- Committed `ci/release-pins.toml` (or equivalent) for plugins/siblings before ongoing distribution  
- Draft-until-all-green + idempotent asset replace  
- In-app version/SHA/build-date  
- Tag `v0.x.y` → downloadable assets for slate install  
- Exit criterion: Windows slate installs from GitHub Release artifact and passes local launch  

### Phase 3 — Signing (follow-on issue)

- Apple notarization + Windows Authenticode **without changing package layout**  
- Optional `SHA256SUMS.sig`  
- Update release notes; remove “unsigned” warning when complete  

## Implementation notes (non-blocking)

Watch these during coding; they do **not** reopen the spec:

1. **macOS arch** — Pin `macos-14` (or equivalent) and/or `--target aarch64-apple-darwin`; never assume `macos-latest` means aarch64.  
2. **Target triples in manifest** — Per-artifact `rust_target_triple` required (already in manifest shape above).  
3. **Plugin pins** — Move from resolve-at-release-start to committed pin file before habitual public releases.  
4. **GUI smoke** — Start → healthy → CI terminate; avoid “must self-exit” false failures.  
5. **SHA256SUMS** — Build only in the aggregator from per-OS `package-meta.json`.  
6. **Idempotent drafts** — Replace same-named assets on re-run; rebuild checksums/manifest each publish attempt.  

## Security notes

- Packaging jobs must not embed Cloud Stripe secrets or billing keys in desktop binaries.
- Release workflow permissions: `contents: write` for Release upload; prefer fine-grained token / `GITHUB_TOKEN` with minimal scope.
- Do not publish notarization/signing certs into logs.

## Documentation updates

| Doc | Change |
|---|---|
| `dpk-ci/docs/reusable-workflows.md` | Document matrix + `binder-desktop-release.yml`, draft policy, manifest/hashes |
| `binder/README.md` | Install from Releases; verify SHA256; build-from-source remains |
| This spec | Stay **Open** until Phase 2 exit criterion met |

## Acceptance criteria (issue)

See GitHub issue #224. Summary:

1. Spec exists with `github_issue`  
2. PR vs Release cadence defined  
3. dpk-ci reusable + binder consumer split defined  
4. Artifact matrix + runner strategy + **arch naming (`x86_64`/`aarch64`)** defined  
5. Phases 1–3 and non-goals explicit  
6. Sibling checkout + **release pin / build-manifest** named  
7. **Package script contract**, **smoke tests**, **SHA256SUMS**, **draft-until-all-green** named  
8. **fail-fast: false** + cargo caching called out  

## Open questions (resolve in plan / Phase 1)

1. Windows slate CPU: **x86_64 vs aarch64**? (Default v1: **x86_64**; add aarch64 if device is WoA.)  
2. Prefer AppImage vs `.deb` for Linux first package? (Default: **AppImage**.)  
3. Should macOS PR matrix run on both arm and Intel? (Default PR: **one** job — **`macos-14` + aarch64 target**, not “whatever macos-latest is.”)  
4. Pin file path: prefer committed `ci/release-pins.toml` before habitual Phase 2 distribution (resolve-at-start OK for first cut only).  

## Related

- Binder app: https://github.com/dpkimball/binder  
- Current reusable CI: `.github/workflows/binder-ci.yml`  
- Billing work is orthogonal (binder#17 / binder-cloud#310); desktop packaging does not depend on billing Cloud deploy.
