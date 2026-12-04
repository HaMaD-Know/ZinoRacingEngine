# ZRE Implementation Roadmap

| Phase | Name | Status | Scope & Notes |
| --- | --- | --- | --- |
| **0** | Workspace & Feasibility Audit | **Done** | Inspected Windows toolchain (`g++ 16.2.0`, `cmake 4.4.4`, `ninja`), GitHub Actions `macos-26` runner, documented architecture & build route. |
| **1** | App Shell & Core Vertical Slice | **Done (CI-verified)** | Native iPadOS app shell, `.zreproj` manager, Metal 3D viewport, hierarchy, inspector, undo/redo, autosave/recovery, `.glb`/`.gltf` import, Play mode with drivable GT prototype. |
| **2** | Editor Foundation Hardening | **Partial** | Command stack, dirty tracking, recovery, and schemas exist; multi-select editing, copy/paste, drag-reparenting in hierarchy, and custom shortcut editor remain. |
| **3** | Asset Pipeline & Online Toolbox | **In Progress** | `My Files` `.glb`/`.gltf` + `Poly Haven` live CC0 models implemented; `ambientCG` v3, `Kenney`, `Sketchfab` OAuth 2.0, textures/audio import, and LOD generation remain. |
| **4** | Renderer Foundation | **Partial** | PBR GGX + clearcoat, directional sun, hemisphere IBL, MSAA 4x, and presets (`Cinematic` default) exist; shadow cascades, point/spot light shading, textures/normal maps, bloom, and IBL cubemaps remain. |
| **5** | Physics & Vehicle Framework | **Partial** | 60 Hz fixed-step bicycle vehicle dynamics + tuning parameters exist; multi-body rigid-body collision response, suspension rays, tire curves, and Vehicle Studio remain. |
| **6** | Track Studio | **Planned** | Spline road authoring, cross-sections, banking, curbs, checkpoints, lap validation. |
| **7** | World / Environment Studio | **Planned** | Terrain sculpting, roads, foliage, weather, day/night, chunk streaming. |
| **8** | Race Systems & AI | **Planned** | `RaceManager` state machine, lap/sector timing, AI racing-line drivers. |
| **9** | UI Maker | **Planned** | Visual responsive HUD/menu designer with live variable bindings. |
| **10** | ZRE Blocks | **Planned** | Visual block programming editor and sandboxed C++ runtime VM. |
| **11** | Audio, Animation, Particles, Camera, Input | **Planned** | Engine audio layers, timeline keyframes, VFX, rebindable input manager. |
| **12** | Debugger, Profiler, QA | **Partial** | Console & live CPU/FPS/thermal profiler implemented; entity debugger & stress tests remain. |
| **13** | MCP / AI Bridge | **Planned** | Native Streamable HTTP MCP server (`ZRE AI Bridge`) with pairing & scoped permissions. |
| **14** | Cross-Platform Runtime Backends | **Planned** | Separate exported game runtime with Vulkan / D3D12 / WebGPU backends. |
| **15** | Build / Export Center | **Partial** | GitHub Actions macOS `.ipa` workflow operational for editor; remote worker protocol & multi-target runtime export remain. |
| **16** | Polish & Release Readiness | **Planned** | Localization, accessibility audit, full real-device iPad Pro M2 performance verification. |
