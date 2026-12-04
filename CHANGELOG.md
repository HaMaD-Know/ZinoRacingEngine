# Changelog

## [0.1.0] - 2026-12-04
### Added
- Replaced previous prototype repository with native **ZRE (Zino Racing Engine)** Phase 0–1 architecture.
- Added C++20 shared engine core (`Engine/Core/`): Math, JSON DOM, Logger, Procedural Meshes, glTF 2.0 / GLB Loader, ECS Scene, Undo/Redo CommandStack, `.zreproj` ProjectManager with atomic save and crash recovery, and 60 Hz VehicleRuntime.
- Added C99 ABI (`Engine/CAPI/zre_c_api.h`) bridging C++20 core to Swift.
- Added automated CTest suite (`Engine/Tests/test_main.cpp`).
- Added native iPadOS SwiftUI + UIKit + Metal editor (`Apple/ZREApp/`) with Home Project Manager, Metal PBR/Grid/Gizmo viewport, Hierarchy, Inspector, Asset Browser (`My Files` + live `Poly Haven` CC0 models), Console, Profiler, Build Center, and Play Mode multi-touch driving HUD.
- Added XcodeGen specification (`Apple/project.yml`) and GitHub Actions macOS `.ipa` workflow (`.github/workflows/zre-ios-ipa.yml`).
- Added full project documentation suite (12 required documents).
