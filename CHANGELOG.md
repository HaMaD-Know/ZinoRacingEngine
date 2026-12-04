# Changelog

## [0.3.0] - 2026-12-04
### Added
- **VFX & Animation Studio (`Engine/Core/Animation.*`, `Particles.*`, `AnimationVFXStudioView.swift`)**: Transform keyframe tracks (`linear`, `easeInOut`, `step`), timeline scrubbing, preset particle emitters (`Tire Smoke`, `Exhaust Flame`, `Sparks`, `Dust`, `Rain`, `Confetti`), live viewport bursts, and live Metal instanced billboard rendering (`particleVertex`/`particleFragment` in `Shaders.metal`).
- **20 Hz Replay & Photo Mode (`Engine/Core/RaceManager.*`, `PlayModeHUDView.swift`)**: In-session replay frame recording with `0.25x`–`2x` playback & scrubbing, free-orbit camera during Replay and Photo Mode, and lossless PNG capture to `Screenshots/`.
- **Prefabs & QA Project Validator (`Engine/Core/Project.*`, `Validator.*`)**: Save & instantiate reusable entity prefabs in Hierarchy, plus automated error/warning validation, broken parent reference repair, and diagnostic JSON export.
- **Renderer Hardware Interface & Standalone Windows/Web Runtimes (`Engine/Renderer/RHI.hpp`, `Runtime/Windows/main_runtime.cpp`, `Engine/Core/Exporter.*`)**: Portable `zre_player.exe` desktop runtime (`--smoke-test` + Win32 OpenGL shell), playable `Builds/WebExport/` (`index.html`, `zre_web_player.js`, `bundle.json`), and `.github/workflows/zre-windows-player.yml`.
- **Remote Build Worker (`Tools/BuildWorker/server.mjs`, `BuildWorkerService.swift`)**: Zero-dependency Node HTTP worker with `/api/v1/capabilities`, `/api/v1/jobs`, Bearer auth, and secret masking.
- **Polish & Accessibility (`QuickStartGuideView.swift`, `RaceStudioView.swift`, `TopToolbarView.swift`)**: In-app Quick-Start Guide modal (`?`) and Reduce Motion camera option.

### Changed
- **Play Test Input (`PlayModeHUDView.swift`, `ZREMetalViewportView.swift`, `ZREInputManager.swift`)**: Completely removed all on-screen touch-screen driving buttons (`GAS`, `BRAKE`, `E-BRAKE`, `LEFT`, `RIGHT`) from Play Test; Play Mode is controlled cleanly via hardware keyboard (`ZREKeyboardMTKView` + `GCKeyboard`) and Bluetooth/MFi `GCController`.

## [0.2.0] - 2026-12-04
### Added
- **Track Studio, World Studio, RaceManager & AI Drivers, PBR Shadow Map Renderer, UI Maker, ZRE Blocks VM, AVAudioEngine & InputManager, Expanded Toolbox, Local MCP AI Bridge, and RuntimeBundle Exporter.**

## [0.1.0] - 2026-12-04
### Added
- Initial Phase 0–1 native iPadOS Metal + C++20 vertical slice, `.zreproj` persistence, glTF/GLB loader, custom ZRE logo, and macOS `.ipa` CI pipeline.
