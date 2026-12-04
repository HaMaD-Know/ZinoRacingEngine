# ZRE Test Plan

## 1. Automated C++20 Unit & Integration Tests (`Engine/Tests/test_main.cpp`)
Run locally on Windows, Linux, or macOS via:
```bash
cmake -S . -B build -G Ninja
cmake --build build
ctest --test-dir build --output-on-failure
```

| Test Case | Coverage |
| --- | --- |
| `TestMathAndPicking` | `Mat4::TRS`, matrix inverse accuracy, Ray-AABB hit & miss intersection |
| `TestJsonRoundTrip` | JSON object/array serialization and re-parsing |
| `TestGltfLoader` | Binary `.glb` parsing from in-memory GLB container, auto-normal generation, bounds computation, corrupt magic header rejection |
| `TestProjectSceneUndoImportAndPlay` | `.zreproj` creation, `Cinematic` default preset, primitive creation, transform undo/redo, GLB import & mesh render data retrieval, autosave recovery journal creation & cleanup on save, project close & reopen verification, Play Mode 60 Hz vehicle acceleration & Stop state restoration |

## 2. CI Build & Artifact Validation (`.github/workflows/zre-ios-ipa.yml`)
Every push / manual dispatch runs on `macos-26`:
1. Builds and executes `zre_tests` natively on macOS (Apple Clang).
2. Generates `Apple/ZinoRacingEngine.xcodeproj` via `xcodegen`.
3. Compiles Swift, Objective-C/C bridging header, C++20 core, and Metal shaders (`Shaders.metal`) into a Release `.xcarchive`.
4. Packages `.ipa` and verifies:
   - `Payload/ZinoRacingEngine.app/ZinoRacingEngine` exists and is an `arm64` Mach-O executable.
   - `Payload/ZinoRacingEngine.app/default.metallib` exists.
   - `Payload/ZinoRacingEngine.app/Info.plist` exists.
   - Records `SHA256SUMS.txt` and `build-manifest.json`.

## 3. Physical iPad Pro (M2) Device Test Checklist (Manual on Device)
Once the `.ipa` is signed/sideloaded onto an iPad Pro M2:
1. Launch ZRE -> verify Home screen renders cleanly in landscape and portrait.
2. Create a `Test Track` project -> verify `Cinematic` preset, Metal 3D viewport renders sky, grid, track pad, start gate, cones, and red GT car.
3. Tap car -> verify Inspector updates and 3D axis gizmo appears. Drag gizmo X/Z -> tap Undo -> verify car snaps back.
4. Import a `.glb` model from iPad Files -> verify thumbnail appears in Project Assets -> tap `Place in Scene`.
5. Tap `Save` -> force-quit app -> relaunch -> reopen project -> verify imported asset and scene edits persist.
6. Tap `Play` -> hold `GAS` and steer -> verify car drives smoothly at 60 Hz with chase camera and speedometer/RPM HUD -> tap `Stop` -> verify car returns to exact editor start position.
