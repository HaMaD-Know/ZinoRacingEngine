# Build & Export Guide

## 1. Local Windows C++20 Core Build & Tests
Windows cannot compile iPadOS Mach-O binaries or Metal `.metallib` shaders natively. Instead, Windows validates the shared C++20 engine core (`zre_core`) and automated suite (`zre_tests`):
```powershell
cmake -S . -B build-win -G Ninja -DCMAKE_CXX_COMPILER=g++
cmake --build build-win
ctest --test-dir build-win --output-on-failure
```

## 2. Building the iPadOS `.ipa` on GitHub Actions (`macos-26`)
Workflow: [`.github/workflows/zre-ios-ipa.yml`](.github/workflows/zre-ios-ipa.yml)

### Unsigned `.ipa` (Default when no Apple signing secrets are configured)
- Triggered automatically on push to `main` or manually via **Actions › ZRE iPadOS IPA Build › Run workflow**.
- Outputs `ZinoRacingEngine-unsigned.ipa`, `SHA256SUMS.txt`, and `build-manifest.json` in the `ZinoRacingEngine-iPadOS-IPA` artifact.
- **Important:** An unsigned `.ipa` cannot be installed directly on stock iPadOS as-is. Re-sign and sideload it using your own Apple ID via AltStore / SideStore / Sideloadly / Xcode.

### Signed `.ipa` (With Repository Secrets)
Configure these four repository secrets under **Settings › Secrets and variables › Actions**:
- `APPLE_TEAM_ID` — 10-character Apple Developer Team ID
- `IOS_CERTIFICATE_P12_BASE64` — Base64-encoded `.p12` signing certificate
- `IOS_CERTIFICATE_PASSWORD` — Password for the `.p12` file
- `IOS_PROVISIONING_PROFILE_BASE64` — Base64-encoded `.mobileprovision` matching `com.zinoracing.zre`

Never commit certificates, provisioning profiles, or passwords into the repository.

## 3. Exported Game Runtime Separation
- Exported racing games (Phase 14–15) link only `Engine/Core/` and the target platform renderer backend without `Apple/ZREApp/` editor UI, asset browser, or MCP server.
- Non-Apple targets (Android `.apk`/`.aab`, Windows `.exe`, Web WASM + WebGPU) require their respective build workers and renderer backends (not yet implemented in v0.1.0).
