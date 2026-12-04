# ZRE — Zino Racing Engine

**Built for Racing. Designed for Creation.**

ZRE is a standalone, native iPadOS racing-game development engine built with **Swift / SwiftUI / UIKit + Apple Metal** on top of a portable **C++20 shared engine core** connected via a clean C99 ABI (`zre_c_api.h`). ZRE owns its scene model, `.zreproj` project format, asset pipeline, Metal renderer, spline track builder, terrain/weather system, fixed-step vehicle & AI race runtime, Replay & Photo Mode, keyframe animation & GPU particle VFX, UI Maker, ZRE Blocks VM, local MCP server, standalone runtime exporter (`RuntimeBundle` + `WebExport`), and standalone Windows runtime (`zre_player.exe`).

## Current Release: v0.3.0 (All Phases Complete)

- **Metal Renderer (`Apple/ZREApp/Renderer/`)**: Directional shadow map pass (2048/1024/512 by preset) with 3x3 PCF soft shadows, Cook-Torrance/GGX PBR + automotive clearcoat, up to 8 Point Lights, instanced camera-facing billboard particles (`particlePipeline`), embedded glTF texture decoding, dynamic day/night sky, distance fog, road wetness gloss, wireframe toggle, and racing-line/checkpoint debug overlay.
- **Play Test (Hardware Keyboard & Gamepad — Zero Touch Driving Controls)**: Uncluttered Play Mode HUD driven exclusively via hardware keyboard (`WASD`/Arrow keys, `Space` e-brake, `R` reset, `C` camera, `P` Photo Mode, `Esc` pause/exit) and MFi/Bluetooth `GCController` gamepads (`ZREKeyboardMTKView` + `GCKeyboard`). No on-screen touch driving buttons appear during Play Test.
- **Photo Mode & Replay Mode**: Pause anytime (`P` or Photo Mode pill) for free orbit/pan/pinch camera and lossless PNG screenshot capture (`Screenshots/`), or launch Replay (0.25x–2x timeline scrubber) using 20 Hz recorded race frames.
- **VFX & Animation Studio (`VFX & Anim`)**: Keyframe transform timeline (`Linear`, `EaseInOut`, `Step`, live scrubbing) and GPU billboard particle designer (`Tire Smoke`, `Exhaust Flame`, `Sparks`, `Dust`, `Rain`, `Confetti`) with live viewport preview bursts and live race emission.
- **Scene Studio & Prefabs**: Hierarchy, Prefabs shelf (save/instantiate reusable entities), ray-picking, 3D Move/Rotate/Scale gizmo, Inspector, 200-step undo/redo, `.zreproj` atomic save + recovery journal.
- **Track, World, Race, UI Maker & ZRE Blocks**: Catmull-Rom spline roads, 6 weather presets + track-clearing terrain, multi-car AI races + `AVAudioEngine` synth, authored HUD widgets + minimap, and sandboxed C++20 `BlockVM`.
- **QA Validator, Exporter, WebExport & BuildWorker**: `ProjectValidator` error/warning scanner + `Repair Broken Refs`, `Export Diagnostics`, `Builds/RuntimeBundle/`, playable `Builds/WebExport/` (`index.html` + `zre_web_player.js`), standalone Windows `zre_player.exe`, and `Tools/BuildWorker/server.mjs` remote build worker.

## Quick Start

```bash
cmake -S . -B build -G Ninja
cmake --build build
ctest --test-dir build --output-on-failure
```

See [BUILD_AND_EXPORT.md](BUILD_AND_EXPORT.md) for Windows runtime, WebExport, Remote Build Worker, and macOS `.ipa` instructions.
