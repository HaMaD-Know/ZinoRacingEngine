# ZRE Development Status

**Last Updated:** 2026-12-04  
**Current Version:** 0.1.0 (Phase 0 + Phase 1 Vertical Slice)

## What Actually Works & Is Tested

### C++20 Shared Core (`Engine/`)
- **Compiled & Tested Locally on Windows (`g++ 16.2.0`, CMake 4.4.4, Ninja):**
  - `zre_core` static library and `zre_tests` executable build cleanly with `-std=c++20 -Wall -Wextra -Wpedantic`.
  - `ctest --test-dir build-win --output-on-failure` passes **100%** (`TestMathAndPicking`, `TestJsonRoundTrip`, `TestGltfLoader`, `TestProjectSceneUndoImportAndPlay`).
- **Implemented Systems:**
  - `Math.hpp`: TRS matrices, Metal `[0, 1]` NDC projection, matrix inversion, Ray-AABB intersection.
  - `Json.hpp`: Standalone JSON parser and pretty serializer.
  - `Mesh.cpp`: Built-in primitives (`cube`, `sphere`, `plane`, `cylinder`, `cone`), `track_pad` (asphalt + red/white curbs + checkered start/finish), and `sample_car` (multi-part GT prototype).
  - `GltfLoader.cpp`: Binary `.glb` (`0x46546C67` magic validation) and JSON `.gltf` parser with auto-generated flat normals when omitted and corrupt-header rejection.
  - `Scene.cpp` & `CommandStack.cpp`: Stable entity IDs, parent-child hierarchy with cycle guard, ray-picking, 200-step undo/redo.
  - `Project.cpp`: `.zreproj` v1 atomic save, rolling scene backup, `Backups/recovery.json` autosave recovery, original-preserving asset import, `Licenses/ATTRIBUTION.json`.
  - `VehicleRuntime.cpp`: Play-mode scene snapshot/restore, 60 Hz fixed-step bicycle dynamics, speed-sensitive steering, handbrake drift grip reduction, automatic 6-speed telemetry, spring-damped chase camera.

### Native iPadOS App (`Apple/ZREApp/`)
- **Build Target:** `iOS 17.0+` (`arm64`, Universal iPad/iPhone target with iPad-first landscape workspace).
- **Compiled & Packaged on GitHub Actions (`macos-26` + Xcode + XcodeGen):** Produces `ZinoRacingEngine-unsigned.ipa` (or signed `.ipa` when Apple signing secrets are provided).
- **Interactive Hardware Verification Status:** Built and validated in CI (`arm64` Mach-O binary + compiled `default.metallib`). Interactive touch/Apple Pencil/M2 GPU execution on a physical iPad Pro M2 has **not yet been run** by the developer because this session is on Windows without a locally tethered iPad.
