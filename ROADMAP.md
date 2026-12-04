# ZRE Implementation Roadmap

| Phase | Name | Status | Scope & Notes |
| --- | --- | --- | --- |
| **0** | Workspace & Feasibility Audit | **Done** | Verified Windows toolchain & GitHub Actions `macos-26` build route. |
| **1** | App Shell & Core Vertical Slice | **Done** | Native iPadOS app shell, `.zreproj` format, Metal viewport, hierarchy, inspector, undo/redo, GLB import. |
| **2** | Editor Foundation | **Done (Core)** | 200-step command stack, atomic save, `Backups/recovery.json`, wireframe/snap/presets, studio switcher. |
| **3** | Asset Pipeline & Online Toolbox | **Done (Core)** | `My Files` `.glb`/`.gltf` + embedded texture decode, `Poly Haven`, `ambientCG` v3, `Kenney` catalog links, `Sketchfab` Keychain auth. |
| **4** | Renderer Foundation | **Done (Core)** | Directional shadow map (PCF 3x3), PBR GGX + clearcoat, 8 point lights, day/night sky, fog, wetness, embedded textures. |
| **5** | Physics & Vehicle Framework | **Done (Core)** | Fixed 60 Hz vehicle dynamics shared by player & AI, barrier containment, surface wetness grip, tuning inspector. |
| **6** | Track Studio | **Done (Core)** | Catmull-Rom spline builder, banking/width/surfaces, curbs/barriers, presets, validator, racing-line debug overlay. |
| **7** | World / Environment Studio | **Done (Core)** | Time-of-day solar lighting, 6 weather presets, fog/wetness, track-clearing procedural terrain generator. |
| **8** | Race Systems & AI | **Done (Core)** | `RaceManager` state machine, countdown, lap/checkpoint timing, AI spline drivers, standings & drift score. |
| **9** | UI Maker | **Done (Core)** | Visual HUD canvas with safe-area & device frames, drag positioning, live Play Mode widget & minimap rendering. |
| **10** | ZRE Blocks | **Done (Core)** | Node graph editor, recipes, validator, pseudocode preview, sandboxed C++20 `BlockVM` with loop guard & trace. |
| **11** | Audio, Camera, Input | **Done (Core)** | Procedural `AVAudioEngine` RPM/tire synth + cues, 5 play cameras, `GCController` gamepad + keyboard + touch. |
| **12** | Debugger, Profiler, QA | **Done (Core)** | Console filter/copy, live Metal/CPU/thermal profiler, 6 automated C++20 test suites. |
| **13** | MCP / AI Bridge | **Done (Core)** | Native `NWListener` Streamable HTTP MCP server (`2026-07-28`), Keychain bearer token, scoped permissions, audit log, self-test. |
| **14–15** | Runtime Exporter & Build Center | **Partial** | `Builds/RuntimeBundle/` standalone exporter + macOS `.ipa` CI workflow done; Vulkan/D3D12/WebGPU game binaries remain planned. |
| **16** | Real-Device M2 Polish & QA | **Pending Device** | Needs interactive verification on physical iPad Pro M2 hardware. |
