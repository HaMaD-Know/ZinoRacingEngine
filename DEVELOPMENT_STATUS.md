# ZRE Development Status

**Last Updated:** 2026-12-04  
**Current Version:** 0.2.0

## Verified Systems
- **C++20 Shared Core (`Engine/`)**: Compiled with GCC 16.2.0 (`-Wall -Wextra -Wpedantic`) and Apple Clang; all 6 CTest suites (`TestMathAndPicking`, `TestJsonRoundTrip`, `TestGltfLoader`, `TestTrackAndWorld`, `TestUIAndBlockVM`, `TestProjectSceneRaceAndExport`) pass 100%.
- **Native iPadOS App (`Apple/ZREApp/`)**:
  - Metal Renderer: directional PCF shadow map, up to 8 point lights, embedded glTF texture loading, day/night sky, distance fog, road wetness gloss, wireframe & track debug overlays.
  - 7 Integrated Studios: `Scene`, `Track`, `World`, `Race`, `UI Maker`, `Blocks`, `AI Bridge`.
  - Audio & Input: real-time `AVAudioEngine` RPM/tire synthesizer + race cues; `GCController` gamepad + hardware keyboard + multi-touch HUD.
  - Toolbox: `Poly Haven`, `ambientCG` v3, `Kenney`, `Sketchfab` (Keychain token).
  - Exporter: writes clean `Builds/RuntimeBundle/` excluding editor & MCP.

## Not Yet Run on Physical Hardware
- Interactive touch/Apple Pencil, `AVAudioEngine` live playback, `NWListener` local Wi-Fi MCP pairing, and Metal M2 frame pacing have been compiled and CI-validated into an `arm64` `.ipa` with `default.metallib`, but not yet executed interactively on a physical iPad Pro M2.
