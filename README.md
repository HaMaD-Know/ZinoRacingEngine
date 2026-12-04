# ZRE — Zino Racing Engine

**Built for Racing. Designed for Creation.**

ZRE is a standalone, native iPadOS racing-game development engine built with **Swift / SwiftUI / UIKit + Apple Metal** on top of a portable **C++20 shared engine core** connected via a clean C99 ABI (`zre_c_api.h`). ZRE owns its scene model, `.zreproj` project format, asset pipeline, Metal renderer, spline track builder, terrain/weather system, fixed-step vehicle & AI race runtime, UI Maker, ZRE Blocks VM, local MCP server, and runtime bundle exporter.

## Current Release: v0.2.0 (All Core Studios & Systems)

- **Metal Renderer (`Apple/ZREApp/Renderer/`)**: Directional shadow map pass (2048/1024/512 by preset) with 3x3 PCF soft shadows, Cook-Torrance/GGX PBR + automotive clearcoat, up to 8 Point Lights, embedded glTF texture decoding, dynamic day/night sky, distance fog, road wetness gloss, wireframe toggle, and racing-line/checkpoint debug overlay.
- **Scene Studio**: Hierarchy, ray-picking, 3D Move/Rotate/Scale gizmo, Inspector, 200-step undo/redo, `.zreproj` atomic save + recovery journal.
- **Track Studio**: Catmull-Rom closed/open splines, road width/banking/surface types, curbs, barriers, start/finish strip, presets (`Grand Prix Circuit`, `Oval Speedway`, `Drift Touge`, `Drag Strip`, `Kart Circuit`), and geometric validation.
- **World & Environment Studio**: Time-of-day solar lighting (`0..24h`), weather presets (`Clear`, `Sunset`, `Overcast`, `Rain`, `Fog`, `Night`), fog & road wetness, and deterministic track-clearing procedural terrain heightmap.
- **Race Studio, AI Drivers, Audio & Input**: `RaceManager` (`Countdown -> Running -> Finished`), up to 3 AI opponents running on the shared physics model, 5 play cameras (`Chase`, `Close Chase`, `Hood`, `Bumper`, `Trackside`), real-time `AVAudioEngine` RPM/tire synthesizer + cues, Bluetooth/MFi `GCController` + hardware keyboard + multi-touch driving HUD.
- **UI Maker**: Visual HUD canvas (`iPad`, `iPhone`, `16:9`) with safe-area guides, drag-and-drop widgets, editable templates, and live Play Mode HUD rendering + minimap.
- **ZRE Blocks**: Visual node/connection editor, recipes, graph validator, non-executable pseudocode preview, and sandboxed C++20 `BlockVM` with 256-step infinite-loop guard.
- **Asset Manager & Online Toolbox**: `My Files` `.glb`/`.gltf` import with CoreGraphics thumbnails, live **Poly Haven** CC0 models (`Powered by Poly Haven`), live **ambientCG API v3**, **Kenney** official links, and **Sketchfab** Keychain token search.
- **ZRE AI Bridge (Local MCP Server)**: Foreground Wi-Fi `NWListener` Streamable HTTP MCP server (`2026-07-28` / `2025-03-26`), Keychain bearer token, read-only default scopes, audit log, destructive delete confirmation, and built-in Self-Test.
- **Build Center & Standalone Exporter**: Real `Builds/RuntimeBundle/` exporter (excluding editor & MCP) with checksums and `Licenses/ATTRIBUTION.json`, plus `.github/workflows/zre-ios-ipa.yml` macOS `.ipa` CI build.

## Quick Start

```bash
cmake -S . -B build -G Ninja
cmake --build build
ctest --test-dir build --output-on-failure
```

See [BUILD_AND_EXPORT.md](BUILD_AND_EXPORT.md) for macOS `.ipa` instructions.
