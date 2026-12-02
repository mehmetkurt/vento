# Unified safe Android release

Root `build.bat` is the ergonomic entry point; it forwards all arguments to `build/vento-unified-safe-release.bat`. That script is the only release implementation for both independent repositories. All checks, build orchestration, APK verification, and update packaging live in its embedded PowerShell payload. No standalone release `.ps1` file is required.

Each run writes **latest-only** per-step logs under `build/logs/` (previous `*.log` files are deleted at start). `Invoke-LoggedCommand` streams every child-process stdout/stderr line to the console **and** the matching step log in real time (line-flushed; not buffered until process exit), then appends `exit_code=` / `result=PASS|FAIL` footers. Typical names: `pipeline.log` (step enter/exit timestamps), `error.log` (last hard failure), `pos-preflight.log`, `pos-pub-get.log`, `pos-gates.log`, `pos-codegen.log`, `pos-version.log`, `pos-analyze.log`, `pos-test.log`, `pos-apk.log`, `keygen-preflight.log`, `keygen-pub-get.log`, `keygen-gates.log`, `keygen-version.log`, `keygen-analyze.log`, `keygen-test.log`, `keygen-apk.log`, `package.log`, `git.log`, `selftest.log`. Analyze/test/apk logs appear only after those steps start; if a run stops earlier, inspect `pipeline.log` and `pos-version.log` / `error.log`.

## Usage

Double-click `build.bat` (or `build\vento-unified-safe-release.bat`). The script **first asks whether this is a TEST or RELEASE build**, then asks which app(s) to build and which version to use. From a terminal at the umbrella root:

```powershell
.\build.bat --both --no-open
.\build.bat --pos --test --no-open
.\build.bat --pos --release --no-open
.\build.bat --pos --version 2.8.6+27 --no-open
.\build.bat --keygen --version 1.1.4+6 --no-open
.\build.bat --both --verify-only --no-open
.\build.bat --self-test --no-open
```

### TEST vs RELEASE profile

| Prompt / flag | Behavior |
| --- | --- |
| **TEST** (`--test` or menu `[T]`) | VentoPOS gets `--dart-define=VP_DESIGN_DEMO_SEED=true` and `--dart-define=VP_AUTO_DEMO_SEED=true`. Suggested version uses the `X.Y.Z-test+N` label. APK aliases land as `VentoPOS-*-test.apk`. First launch auto-seeds Soft UI demo data once (prefs marker); Settings still shows Demo Veri Yükle/Sil. Suitable for clean test-phone installs. |
| **RELEASE** (`--release` or menu `[R]`, default) | No demo-seed dart-defines (field SSOT). Version stays `X.Y.Z+N`. APK aliases stay `VentoPOS-*-release.apk`. |

Use versions higher than the currently published APKs. The examples above are illustrative; inspect the current `pubspec.yaml` and published build first.

Automatic selection compares the working-tree version with both Git HEAD and the verified previous APK. A prepared version is reused only if its build is higher than the published APK. Otherwise, the default increments the patch and uses `max(source build, previous APK build) + 1`. For example, source `2.8.5+26` and published build `26` produce `2.8.6+27`, even when HEAD still contains `2.8.4+25`. Retrying an unpublished prepared version keeps that version. Explicit versions and the keep-version option must still pass the strict increasing-build check.

| Option | Behavior |
| --- | --- |
| `--test` | TEST profile: demo seed ON + `X.Y.Z-test+N` packaging for VentoPOS. |
| `--release` | RELEASE profile: demo seed OFF / field SSOT (also the interactive default). |
| `--pos`, `--ventopos` | Build only VentoPOS. |
| `--keygen` | Build only the administrator app. |
| `--both`, `--all` | Build and verify both before publishing either APK alias. |
| `--pos-version X.Y.Z(+-test)+N` | Set the VentoPOS version explicitly. |
| `--keygen-version X.Y.Z+N` | Set the Keygen version explicitly. |
| `--version X.Y.Z(+-test)+N` | Explicit version for a single selected target. |
| `--verify-only` | Read-only checks against existing APKs, certificate pins, signing configuration, source compatibility, and secret tracking. No version, build, or Git mutation. |
| `--self-test` | Isolated automatic-version selection/retry, certificate rejection, increasing-build, atomic publication, missing-tool, and ZIP integrity checks. Uses temporary fixtures, not production builds. |
| `--no-open` | Do not open the resulting release folder. |
| `--commit` | Commit selected repository changes after successful packaging. |
| `--push` | Commit and push selected repositories after successful packaging. |
| `--no-push` | Compatibility alias for local commit without push. |
| `--no-git` | Disable Git mutations; this is the default. |
| `--help` | Show command help. |

`--skip-codegen` is intentionally rejected. Release generation must regenerate Drift code and pass analysis and tests. CLI calls do not pause; double-click mode pauses at exit.

## Safety sequence

1. Validate all selected repositories before building: package IDs, minimum/target SDK, Java target, production signing properties and keystore, unchanged licensing public key/protocol, and secret/artifact tracking.
2. Require Android `aapt` and `apksigner`. Verify each existing canonical APK against its repository's `android/release_certificate.sha256`. Pins must match the **field production certificate** used for offline sideload updates (not a rotated unused key). Confirm installed devices with `apksigner verify --print-certs` on a pulled APK when in doubt; see Project store `docs/keystore-rotate.md`.
3. Require the new APK build number to exceed the previously published APK. Synchronize `pubspec.yaml` with application version constants.
4. Resolve dependencies, regenerate VentoPOS Drift code, run static analysis, and run the complete test suite. A failure stops release generation.
5. Build production-signed obfuscated APKs. Keep version-specific debug symbols outside distribution packages. Delete stale build candidates before building so failed commands cannot reuse old APKs.
6. Verify candidate package, version name, version code, signature validity, and exact pinned production certificate. Do not overwrite existing published aliases during this phase.
7. Stage versioned APKs, SHA-256 files, an installation guide, and a release manifest. Build ZIPs and read back each APK from the archive to verify its hash.
8. Publish the complete release folders/ZIPs, then replace repository APK aliases using same-directory temporary files and atomic replacement.
9. Run Git commit/push only if explicitly requested by a flag. The two repositories remain independent.

## Outputs

Workspace `dist/` contains a timestamped release folder, ZIP, and ZIP SHA-256 file. A release containing both applications is named `Vento-admin-release-*` and is administrator-only. Separate `VentoPOS-update-*` and `VentoPOS_Keygen-admin-update-*` packages are also created. Send only the VentoPOS package to customers.

Each package contains only the selected versioned APK(s), APK SHA-256 files, `release-manifest.json`, and `INSTALLATION.txt`. The manifest records versions/builds, certificate and file hashes, source commit IDs, and whether the source tree contained uncommitted changes.

### Customer / administrator APK isolation

- **Customer path:** `ventoPOS/dist/` may contain only VentoPOS APKs. It must **never** receive a Keygen APK mirror or copy.
- **Administrator path:** Keygen APKs stay under `ventoPOS_Keygen/dist/` and under the workspace root administrator package folders (`dist/VentoPOS_Keygen-admin-update-*` / `dist/Vento-admin-release-*`).
- The unified release script must not publish `VentoPOS_Keygen-release.apk` into `ventoPOS/dist/`.

### APK file naming (unique per version+build)

Every published APK uses a **versioned** filename so rebuilds do not collide on a fixed name:

- **VentoPOS RELEASE:** `VentoPOS-v{version}-build{N}-release.apk` plus mutable latest alias `VentoPOS-release.apk` (preflight previous-build pointer)
- **VentoPOS TEST:** `VentoPOS-v{version}-test-build{N}-test.apk` only — **no** fixed `VentoPOS-test.apk` alias (TEST may overwrite the same versioned file while iterating)
- **Keygen RELEASE:** `VentoPOS_Keygen-v{version}-build{N}-release.apk` plus mutable latest alias `VentoPOS_Keygen-release.apk`

Release versioned archives are **immutable** (same path, different content → fail and ask for a higher build). TEST versioned archives are overwrite-friendly for the same `version+build`.

Older versioned APKs and release packages remain available. Build failures preserve the prior APK aliases. Packaging or publication I/O failures stop the command; completed versioned packages and staging files remain for diagnosis. Multi-file alias replacement is not a distributed filesystem transaction.

## Secrets and update continuity

Keep `android/key.properties`, keystores, signing seeds, build outputs, and debug symbols out of Git. Local signing files are required and must not be deleted when removing them from the Git index. Removing tracking does not erase secrets from existing Git history or previously distributed APKs; this workflow does not rewrite history or rotate production keys.

Keygen seeds are provisioned through the app's signing-key setup screen and stored in platform secure storage. Legacy preference seeds migrate after validation and a verified secure-storage write. Builds never accept `VP_KEYGEN_PRIVATE_SEED` through `--dart-define`. Existing administrator installs that relied exclusively on the old embedded seed need the existing administrator seed provisioned once after updating. Customer-app verification keys and tokens remain unchanged.

Install the new APK over the existing application without uninstalling it. Database migration, license continuity, and receipt-sequence tests run before release. Actual physical-device installation, OEM behavior, and Bluetooth printing still require field verification.

## Upgrade safety backups (operators & support)

In-place upgrades produce **two different** automatic safety artifacts. Support must pick the right one:

1. **Pre-migration SQLite** (`…/pre_migration_backups/before_v*_to_v_*.sqlite`) — written by `prepareNativeDatabase` with `VACUUM INTO` **before** Drift schema migration. Use this when recovering from a failed migration or when the old schema must be restored bit-for-bit.
2. **Post-shell JSON** (`…/ventopos_pre_upgrade_backups/ventopos_pre_upgrade_b*_to_b_*.json`) — written by `AppUpgradeSafetyManager` after `AppShellScreen` starts, from the database **after** migration. Use this for portable logical restore through the app backup path; it is **not** a pre-schema SQLite clone.

Uninstalling the app deletes both folders with application data. Day-to-day operator backups remain under Settings → Yedekleme. See `ventoPOS/README.md` for the operator table.
