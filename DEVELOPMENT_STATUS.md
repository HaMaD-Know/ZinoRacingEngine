# ZRE Development Status

**Last Updated:** 2026-12-04  
**Current Version:** 0.3.0

## Verified Systems
- **C++20 Shared Core (`Engine/`)**: Compiled cleanly on Windows GCC 16.2.0 (`-Wall -Wextra -Wpedantic`), Windows CI, and Apple Clang (`macos-26`); `ctest` (`zre_unit_and_integration_tests`) covers Math/Picking, JSON, glTF/GLB, Track/World, UI/BlockVM, Project/Race/AI, Animation keyframes, Particles/VFX, 20 Hz Replay recording/scrubbing, Prefabs, Project Validator/Repair, and RuntimeBundle + WebExport generation.
- **Standalone Windows Player (`Runtime/Windows/main_runtime.cpp` -> `zre_player.exe`)**: Editor-free standalone C++20 runtime supporting `--smoke-test` headless simulation verification and interactive Win32 OpenGL window execution.
- **Native iPadOS App (`Apple/ZREApp/`)**:
  - Metal Renderer: directional PCF shadow map, up to 8 point lights, instanced camera-facing billboard `particlePipeline`, embedded glTF texture loading, dynamic sky/fog/wetness, Photo Mode PNG snapshot capture.
  - 8 Integrated Studios: `Scene` (+ Prefabs), `Track`, `World`, `Race`, `VFX & Anim`, `UI Maker`, `Blocks`, `AI Bridge`.
  - Play Test Input: Hardware keyboard (`ZREKeyboardMTKView` + `GCKeyboard`) and Bluetooth/MFi `GCController` only — **all on-screen touch driving controls have been removed**.
  - Build Center & Remote Build Worker: `ProjectValidator`, `Export Diagnostics`, `Builds/RuntimeBundle/`, `Builds/WebExport/`, and `Tools/BuildWorker/server.mjs` syntax-verified with Node 24 + wired in `BuildWorkerService.swift`.

## Not Yet Run on Physical iPad Pro M2 Hardware
- Interactive Apple Pencil/trackpad editing, `AVAudioEngine` live playback, `NWListener` local Wi-Fi MCP pairing, and Metal M2 frame pacing have been compiled and CI-validated into an `arm64` `.ipa` with `default.metallib`, and await interactive execution on physical iPad Pro M2 hardware.
