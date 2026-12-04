# ZRE Implementation Roadmap

| Phase | Name | Status | Scope & Notes |
| --- | --- | --- | --- |
| **0** | Workspace & Feasibility Audit | **Done** | Verified Windows MinGW toolchain, Node 24, and GitHub Actions `macos-26` + `windows-latest` workflows. |
| **1** | App Shell & Core Vertical Slice | **Done** | Native iPadOS app shell, `.zreproj` format, Metal viewport, hierarchy, inspector, undo/redo, GLB import. |
| **2** | Editor Foundation & Prefabs | **Done (Core)** | 200-step command stack, atomic save, recovery journal, Prefab save/instantiate shelf, wireframe/snap/presets. |
| **3** | Asset Pipeline & Online Toolbox | **Done (Core)** | `My Files` `.glb`/`.gltf` + embedded textures, `Poly Haven`, `ambientCG` v3, `Kenney`, `Sketchfab` Keychain auth. |
| **4** | Renderer Foundation & Particles | **Done (Core)** | Directional PCF 3x3 shadow map, PBR GGX + clearcoat, 8 point lights, instanced billboard particles (`RHI.hpp` abstraction), sky/fog/wetness. |
| **5** | Physics & Vehicle Framework | **Done (Core)** | Fixed 60 Hz vehicle dynamics shared by player & AI, barrier containment, surface wetness grip, tuning inspector. |
| **6** | Track Studio | **Done (Core)** | Catmull-Rom spline builder, banking/width/surfaces, curbs/barriers, presets, validator, racing-line debug overlay. |
| **7** | World / Environment Studio | **Done (Core)** | Time-of-day solar lighting, 6 weather presets, fog/wetness, track-clearing procedural terrain generator. |
| **8** | Race Systems, Replay & Photo Mode | **Done (Core)** | `RaceManager` state machine, AI drivers, 20 Hz Replay scrubber (0.25x–2x), free-orbit Photo Mode + PNG capture. |
| **9** | UI Maker | **Done (Core)** | Visual HUD canvas with safe-area & device frames, drag positioning, live Play Mode HUD & minimap. |
| **10** | ZRE Blocks & Animation Studio | **Done (Core)** | Node graph editor + C++20 `BlockVM` (256-step loop guard), plus Transform Keyframe timeline & Particle VFX Studio. |
| **11** | Audio, Camera, Hardware Input | **Done (Core)** | `AVAudioEngine` RPM/tire synth + cues, 5 play cameras + Reduce Motion option, hardware keyboard (`ZREKeyboardMTKView`/`GCKeyboard`) & `GCController` gamepad (no touch driving controls in Play Test). |
| **12** | Debugger, QA Validator & Profiler | **Done (Core)** | `ProjectValidator` + ref repair, diagnostic JSON export, live Metal/CPU/thermal profiler, Quick-Start guide, C++20 test suite. |
| **13** | MCP / AI Bridge | **Done (Core)** | Native `NWListener` Streamable HTTP MCP server (`2026-07-28`), Keychain bearer token, scoped permissions, audit log, self-test. |
| **14–15** | Runtime Exporter, Desktop/Web & BuildWorker | **Done (Core + Desktop/Web)** | Clean `Builds/RuntimeBundle/`, playable `Builds/WebExport/`, standalone Windows `zre_player.exe` + CI, and `Tools/BuildWorker/server.mjs` + `BuildWorkerService.swift`. Android `.apk`/`.aab` requires external Android SDK worker. |
| **16** | Real-Device M2 Polish & QA | **Ready for Device** | Reduce Motion option, in-app Quick-Start Guide, Diagnostic Bundle, CI `.ipa` & Windows `.exe` verified; awaiting physical iPad Pro M2 run. |
