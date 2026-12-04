# Known Issues & Current Limitations (v0.3.0)

1. **Physical iPad M2 Testing Pending:** Verified via local Windows MinGW build/CTest/smoke test, Windows CI, and macOS CI Xcode `.xcarchive` (`arm64` Mach-O + `default.metallib`); interactive Apple Pencil/audio/MCP/M2 frame pacing on a physical iPad Pro M2 has not yet been executed.
2. **Unsigned IPA Default:** Until Apple Developer signing secrets are configured in GitHub repository secrets, CI produces `ZinoRacingEngine-unsigned.ipa`, which must be re-signed (SideStore / AltStore / Sideloadly / Xcode) to install on iPad.
3. **Play Test Requires Hardware Keyboard or Gamepad:** By design (per user requirement), all on-screen touch driving buttons (`GAS`, `BRAKE`, `E-BRAKE`, `LEFT`, `RIGHT`) are removed from Play Test; use a hardware keyboard (`WASD`/Arrows + `Space`) or a Bluetooth/MFi gamepad.
4. **Skeletal glTF Skinning:** Entity transform keyframe animation is implemented; full multi-bone skeletal skinning rigs and Android `.apk`/`.aab` Gradle native shells remain future work.
5. **Web & Windows Parity:** `Builds/WebExport/` runs in browsers using Canvas2D physics/track projection + WebGPU capability probing, and `zre_player.exe` uses a lightweight Win32 OpenGL runtime shell rather than full Metal PBR shader parity.
