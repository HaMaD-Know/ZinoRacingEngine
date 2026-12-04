# Build & Export Guide

## 1. Local Windows C++20 Core & Standalone Player Build
Windows compiles the shared C++20 core (`zre_core`), test suite (`zre_tests`), and standalone desktop player (`zre_player.exe`):
```powershell
cmake -S . -B build-win -G Ninja -DCMAKE_CXX_COMPILER=g++
cmake --build build-win
ctest --test-dir build-win --output-on-failure
.\build-win\zre_player.exe --smoke-test
```
You can also launch a `.zreproj` directory or exported `RuntimeBundle` interactively on Windows:
```powershell
.\build-win\zre_player.exe path\to\MyProject
```

## 2. Playable WebExport & RuntimeBundle
Inside ZRE's **Build Center** (`Export RuntimeBundle + WebExport`):
- `Builds/RuntimeBundle/` contains the editor-free JSON scene, track, world, UI, blocks, animation, particles, assets, checksums, and `Licenses/ATTRIBUTION.json`.
- `Builds/WebExport/` contains a playable browser runtime (`index.html`, `zre_web_player.js`, `bundle.json`) with a WebGPU adapter capability badge and interactive Canvas2D racing runtime (`WASD`/Arrows + `Space`). Serve over HTTP (`npx serve` or `python -m http.server`).

## 3. Remote Build Worker (`Tools/BuildWorker/server.mjs`)
Run on a build machine (macOS for Xcode `.ipa` or Windows/Linux for CMake targets):
```bash
ZRE_WORKER_TOKEN="replace-with-strong-secret" node Tools/BuildWorker/server.mjs --port 8420
```
Enter the Worker URL and Bearer token inside ZRE **Build Center › Remote Build Worker** and tap **Probe Worker**.

## 4. Building the iPadOS `.ipa` on GitHub Actions (`macos-26`)
Workflow: [`.github/workflows/zre-ios-ipa.yml`](.github/workflows/zre-ios-ipa.yml)
- Produces `ZinoRacingEngine-unsigned.ipa` by default (re-sign with Apple ID via SideStore / AltStore / Sideloadly / Xcode), or a signed `.ipa` when `APPLE_TEAM_ID`, `IOS_CERTIFICATE_P12_BASE64`, `IOS_CERTIFICATE_PASSWORD`, and `IOS_PROVISIONING_PROFILE_BASE64` secrets are configured.
