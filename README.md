# ZRE — Zino Racing Engine

**Built for Racing. Designed for Creation.**

ZRE is a standalone, native iPadOS racing-game development engine built with **Swift / SwiftUI / UIKit + Apple Metal** on top of a portable **C++20 shared engine core** connected via a clean C99 ABI (`zre_c_api.h`). ZRE owns its scene model, `.zreproj` project format, asset pipeline, Metal renderer, fixed-step vehicle simulation, and build architecture—with zero hidden third-party game engines.

## Current Milestone: Phase 0 Audit + Phase 1 Vertical Slice

- **Native iPadOS App (`Apple/ZREApp/`)**:
  - Home / Project Manager (`HomeView`) with racing templates (`Test Track`, `Circuit Racing`, `Drift Course`, `Drag Strip`, `Empty Scene`), recent `.zreproj` projects, duplicate/delete, crash-recovery detection, and Metal device diagnostics.
  - Real interactive Metal 3D viewport (`ZREMetalRenderer` + `Shaders.metal`): atmospheric sky, Cook-Torrance/GGX PBR metallic-roughness + automotive clearcoat shading, anti-aliased procedural ground grid & world axes, MSAA 4x (with runtime fallback), ray-picking, 3D Move/Rotate/Scale axis gizmo, perspective/orthographic camera presets, and live chase camera in Play mode.
  - Full-stack Editor Workspace: Scene Hierarchy (create primitives/cars/lights/cameras, search, visibility/lock, rename, duplicate, delete), context-sensitive Properties/Inspector (Transform, MeshRenderer, PBR Material, VehicleController, Light, Camera, Collider), Asset Browser (`My Files` `.glb`/`.gltf` import with CoreGraphics mesh thumbnails + `Poly Haven` live CC0 catalog), Console, live Profiler, and honest Build Center.
  - Play Mode with fixed-timestep (60 Hz) vehicle dynamics, multi-touch gas/brake/steer/handbrake controls, speedometer/RPM/gear HUD, and exact editor scene restoration on Stop.
- **Portable C++20 Shared Core (`Engine/`)**:
  - `Math.hpp`, `Json.hpp`, `Logger`, `Mesh` (primitives, test track pad, GT prototype car), `GltfLoader` (binary `.glb` & JSON `.gltf` parser with signature validation), `Scene`, `CommandStack` (undo/redo up to 200 operations), `ProjectManager` (`.zreproj` atomic save + `Backups/recovery.json`), `VehicleRuntime`, and `zre_c_api.h`.

## Quick Start

### 1. Build & Test C++20 Core Locally (Windows / macOS / Linux)
```bash
cmake -S . -B build -G Ninja
cmake --build build
ctest --test-dir build --output-on-failure
```

### 2. Build the iPadOS `.ipa`
See [BUILD_AND_EXPORT.md](BUILD_AND_EXPORT.md) and `.github/workflows/zre-ios-ipa.yml`. On a macOS runner or Mac with Xcode + XcodeGen:
```bash
cd Apple
xcodegen generate
xcodebuild -project ZinoRacingEngine.xcodeproj -scheme ZinoRacingEngine -configuration Release -destination "generic/platform=iOS" archive
```

## Documentation Index
- [ARCHITECTURE.md](ARCHITECTURE.md)
- [ROADMAP.md](ROADMAP.md)
- [DEVELOPMENT_STATUS.md](DEVELOPMENT_STATUS.md)
- [CHANGELOG.md](CHANGELOG.md)
- [TEST_PLAN.md](TEST_PLAN.md)
- [BUILD_AND_EXPORT.md](BUILD_AND_EXPORT.md)
- [SECURITY_MODEL.md](SECURITY_MODEL.md)
- [ASSET_LICENSES_AND_PROVIDERS.md](ASSET_LICENSES_AND_PROVIDERS.md)
- [MCP_INTEGRATION.md](MCP_INTEGRATION.md)
- [PLATFORM_COMPATIBILITY.md](PLATFORM_COMPATIBILITY.md)
- [KnownIssues.md](KnownIssues.md)
