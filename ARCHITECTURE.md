# ZRE Architecture

## ADR-001: C++20 Shared Engine Core + C99 ABI + Native Swift/Metal iPadOS Editor

- **Status:** Accepted (Phase 0)
- **Context:** The primary authoring device is an iPad Pro (Apple M2, iPadOS), while exported games must remain cleanly separated from editor UI and target iPadOS/iOS, Android, Windows, and Web in future phases. Local development may occur on Windows without a Mac on desk.
- **Decision:**
  1. All engine state, math, JSON serialization, ECS scene graph, undo/redo command stack, `.zreproj` persistence, glTF/GLB asset parsing, and fixed-step vehicle runtime live in portable **C++20** (`Engine/Core/`), compilable on Windows (MinGW/MSVC), Linux, and macOS/iOS.
  2. Cross-language communication crosses a single narrow **C99 ABI** (`Engine/CAPI/zre_c_api.h`) using opaque `ZREContext*` handles and tightly packed `ZREVertex` (48-byte) buffers.
  3. The iPadOS editor (`Apple/ZREApp/`) is native **Swift + SwiftUI + UIKit + Metal/MetalKit**, never a web wrapper or desktop port.
  4. Exported games will link `Engine/Core/` + platform renderer backend without `Apple/ZREApp/` editor views or MCP server code.

## High-Level Module Map

| Layer | Directory / Files | Responsibility |
| --- | --- | --- |
| **C++20 Core** | `Engine/Core/Math.hpp`, `Json.hpp`, `PathUtil.hpp` | Linear algebra, Metal `[0, 1]` NDC matrices, ray-AABB intersection, JSON DOM |
| **Scene & Undo** | `Engine/Core/Scene.*`, `CommandStack.*` | Stable `uint64_t` entities, parent-child world transforms, ray picking, 200-step undo/redo |
| **Assets & Meshes** | `Engine/Core/Mesh.*`, `GltfLoader.*` | Procedural primitives/track/GT car, binary `.glb` & JSON `.gltf` validation and parsing |
| **Project Format** | `Engine/Core/Project.*` | `.zreproj` v1 package creation, atomic writes, rolling backups, `Backups/recovery.json`, `Licenses/ATTRIBUTION.json` |
| **Play Runtime** | `Engine/Core/VehicleRuntime.*` | Snapshot/restore on Play/Stop, 60 Hz fixed-step bicycle vehicle dynamics, chase camera |
| **C99 ABI Bridge** | `Engine/CAPI/zre_c_api.*` | Opaque context API imported via `ZRE-Bridging-Header.h` |
| **Metal Renderer** | `Apple/ZREApp/Renderer/*` | `MTKViewDelegate`, Cook-Torrance/GGX + clearcoat shader, sky, anti-aliased grid, 3D axis gizmo |
| **iPadOS UI & Services** | `Apple/ZREApp/App/*`, `Views/*`, `Services/*` | Home/Project Manager, Workspace panels, Document Picker import, Poly Haven adapter |

## `.zreproj` Package Layout (Schema v1)

```text
ProjectName.zreproj/
  ZREProject.json
  Config/
    ProjectSettings.json
    RenderProfiles.json
    BuildProfiles/
  Scenes/
    MainScene.json
  Assets/
    Originals/           # Unmodified imported source files
    Runtime/
  Licenses/
    ATTRIBUTION.json     # Provider, source URL, license, attribution manifest
  Backups/
    MainScene.prev.json
    recovery.json        # Written on autosave; removed on clean save
  Cache/
    Thumbnails/          # Regenerable PNG mesh previews
```
