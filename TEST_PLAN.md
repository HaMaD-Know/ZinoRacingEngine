# ZRE Test Plan

## 1. Automated C++20 Unit & Integration Tests (`Engine/Tests/test_main.cpp`)
```bash
cmake -S . -B build -G Ninja
cmake --build build
ctest --test-dir build --output-on-failure
```

| Test Suite | Coverage |
| --- | --- |
| `TestMathAndPicking` | TRS matrices, inverse, Ray-AABB picking |
| `TestJsonRoundTrip` | JSON object/array serialization and parsing |
| `TestGltfLoader` | Binary `.glb` parsing, auto-normals, bounds, corrupt header rejection |
| `TestTrackAndWorld` | Spline track mesh & validator, deterministic terrain heightmap, weather presets |
| `TestUIAndBlockVM` | `UIScreen` JSON round-trip, `BlockGraph` validation, pseudocode preview, `BlockVM` loop guard |
| `TestProjectSceneRaceAndExport` | `.zreproj` create/save/reopen, undo/redo, GLB import, `RuntimeBundle` + `WebExport` output, multi-car `RaceManager` with 2 AI drivers, 20 Hz Replay recording/scrubbing, Animation keyframes, Particle bursts/render data, Prefab save/instantiate, and `ProjectValidator` + ref repair |

## 2. Standalone Runtime & Build Worker Checks
```powershell
.\build-win\zre_player.exe --smoke-test
node --check Tools\BuildWorker\server.mjs
```

## 3. CI Build & Artifact Validation
- **iPadOS (`.github/workflows/zre-ios-ipa.yml`)**: Runs `zre_tests` on `macos-26`, generates `ZinoRacingEngine.xcodeproj` via XcodeGen, builds `Release` `.xcarchive`, and validates `arm64` Mach-O, compiled `default.metallib`, `Info.plist`, `SHA256SUMS.txt`, and `build-manifest.json`.
- **Windows (`.github/workflows/zre-windows-player.yml`)**: Builds `zre_core`, `zre_tests`, and `zre_player.exe` on `windows-latest`, runs `ctest` and `zre_player.exe --smoke-test`, and uploads `zre_player.exe`.
