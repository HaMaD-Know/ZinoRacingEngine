# Platform Compatibility

## ZRE Editor Application
| Platform | Status | Graphics API | Notes |
| --- | --- | --- | --- |
| **iPadOS 17.0+ (arm64)** | **Supported (Primary)** | Apple Metal (`MTKView`) | Native Metal PBR + instanced billboard particles, hardware keyboard & `GCController` Play Mode (no touch driving buttons in Play Test). |
| **iOS 17.0+ (arm64)** | **Compiles** | Apple Metal (`MTKView`) | Universal target (`TARGETED_DEVICE_FAMILY: 1,2`); layout optimized for iPad screen real estate. |

## Exported Game Targets & Standalone Runtimes
| Target | Status | Backend | Delivery / Worker Requirement |
| --- | --- | --- | --- |
| **iPadOS / iOS** | **CI Verified** | Apple Metal | macOS + Xcode `.github/workflows/zre-ios-ipa.yml` or remote macOS `Tools/BuildWorker` |
| **Windows Desktop** | **CI & Local Verified** | Win32 OpenGL / C++20 `RHI` | Built natively via CMake (`zre_player.exe`) & `.github/workflows/zre-windows-player.yml` |
| **Web** | **Export Verified** | WebGPU probe + Canvas2D | Generated directly in `Builds/WebExport/` (`index.html`, `zre_web_player.js`, `bundle.json`) |
| **Android** | **Worker / Shell Planned** | Vulkan | Requires Android SDK/NDK + Gradle worker on host machine |
