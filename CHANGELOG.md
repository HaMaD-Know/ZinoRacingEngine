# Changelog

## [0.2.0] - 2026-12-04
### Added
- **Track Studio (`Engine/Core/Track.*`, `TrackStudioView.swift`)**: Catmull-Rom spline road generator, banking, widths, surface types, curbs, barriers, 5 presets, track validator, and 3D racing-line/checkpoint overlay.
- **World & Environment Studio (`Engine/Core/World.*`, `WorldStudioView.swift`)**: Time-of-day solar model, 6 weather presets, fog/wetness controls, and track-clearing procedural terrain heightmap.
- **Race Manager & AI Drivers (`Engine/Core/RaceManager.*`, `RaceStudioView.swift`)**: Countdown/Running/Finished states, sequential checkpoints & lap timing, up to 3 AI drivers running on shared physics, standings leaderboard, and drift score.
- **Metal Renderer Upgrades (`Shaders.metal`, `ZREMetalRenderer.swift`)**: Directional shadow map pass (3x3 PCF), 8 point lights, embedded glTF baseColor texture loading, dynamic sky/fog/wetness, wireframe mode, and 5 play camera modes.
- **UI Maker (`Engine/Core/UIScreen.*`, `UIMakerView.swift`, `PlayModeHUDView.swift`)**: Interactive HUD canvas with device frames, safe area overlay, drag-and-drop widgets, templates, and live Play Mode HUD + track minimap.
- **ZRE Blocks (`Engine/Core/BlockVM.*`, `BlocksStudioView.swift`)**: Visual node/connection graph editor, recipes, validator, pseudocode preview, and sandboxed C++20 interpreter with 256-step infinite-loop guard.
- **Audio & Input (`ZREAudioEngine.swift`, `ZREInputManager.swift`)**: Real-time `AVAudioEngine` RPM/slip synth + cues, `GCController` gamepad & hardware keyboard controls.
- **Expanded Toolbox (`ToolboxService.swift`)**: Added `ambientCG` API v3 search, `Kenney` catalog links, and `Sketchfab` Keychain OAuth token support.
- **ZRE AI Bridge (`ZREMCPServer.swift`, `MCPBridgeView.swift`)**: Native `NWListener` Streamable HTTP MCP server (`2026-07-28` / `2025-03-26`), Keychain bearer token, read-only default permissions, audit log, confirmation modal, and self-test.
- **Standalone Runtime Exporter (`Engine/Core/Exporter.*`)**: Exports clean `Builds/RuntimeBundle/` excluding editor & MCP, with checksums and `Licenses/ATTRIBUTION.json`.

## [0.1.0] - 2026-12-04
### Added
- Initial Phase 0–1 native iPadOS Metal + C++20 vertical slice, `.zreproj` persistence, glTF/GLB loader, custom ZRE logo, and macOS `.ipa` CI pipeline.
