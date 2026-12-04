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
| `TestTrackAndWorld` | Spline track mesh & validator (valid vs degenerate rejection), deterministic terrain heightmap, weather presets |
| `TestUIAndBlockVM` | `UIScreen` JSON round-trip, `BlockGraph` validation, pseudocode preview, `BlockVM` event execution, 256-step infinite-loop guard |
| `TestProjectSceneRaceAndExport` | `.zreproj` create/save/reopen, undo/redo, GLB import, `RuntimeBundle` export validation, multi-car `RaceManager` with 2 AI drivers & shared physics |

## 2. CI Build & Artifact Validation (`.github/workflows/zre-ios-ipa.yml`)
- Runs `zre_tests` natively on macOS (`Apple Clang`).
- Generates `ZinoRacingEngine.xcodeproj` via XcodeGen, compiles Swift + C++20 + `Shaders.metal` into `Release` `.xcarchive`.
- Validates `arm64` Mach-O executable, compiled `default.metallib`, `Info.plist`, `SHA256SUMS.txt`, and `build-manifest.json`.
