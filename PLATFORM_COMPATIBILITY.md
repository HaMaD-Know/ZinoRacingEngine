# Platform Compatibility

## ZRE Editor Application
| Platform | Status | Graphics API | Notes |
| --- | --- | --- | --- |
| **iPadOS 17.0+ (arm64)** | **Supported (Primary)** | Apple Metal (`MTKView`) | Designed for iPad Pro M2 landscape workspace; adapts to compact widths and portrait. Queries `supportsTextureSampleCount(4)` with 1x fallback. |
| **iOS 17.0+ (arm64)** | **Compiles** | Apple Metal (`MTKView`) | Universal target (`TARGETED_DEVICE_FAMILY: 1,2`); layout optimized for iPad screen real estate. |
| **Windows / macOS Editor** | **Not an Editor Target** | — | ZRE's editor is iPad-native; Windows/macOS compile and test the shared C++20 core (`zre_core` / `zre_tests`) and macOS builds the `.ipa`. |

## Exported Game Targets (Runtime)
| Target | Status | Backend | Worker Requirement |
| --- | --- | --- | --- |
| **iPadOS / iOS** | **Phase 14–15** | Metal | macOS + Xcode worker |
| **Android** | **Phase 14–15 Planned** | Vulkan | Android SDK/NDK + Gradle worker |
| **Windows** | **Phase 14–15 Planned** | D3D12 / Vulkan | Windows toolchain worker |
| **Web** | **Phase 14–15 Planned** | WebGPU (WASM) | Emscripten / Web toolchain |
