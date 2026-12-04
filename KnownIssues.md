# Known Issues & Current Limitations (v0.2.0)

1. **Physical iPad M2 Testing Pending:** Verified via local Windows CMake/CTest (`zre_tests`) and macOS CI Xcode 26.6 archive (`arm64` Mach-O + `default.metallib`); interactive touch/audio/MCP/M2 frame pacing on a physical iPad Pro M2 has not yet been executed.
2. **Unsigned IPA Default:** Until Apple Developer signing secrets are added to GitHub repository secrets, CI produces `ZinoRacingEngine-unsigned.ipa`, which must be re-signed (SideStore / AltStore / Sideloadly / Xcode) to install on iPad.
3. **Non-Apple Export Binaries:** Build Center exports a complete standalone `Builds/RuntimeBundle/` (JSON scenes/tracks/worlds/UI/blocks + assets + `Licenses/ATTRIBUTION.json`), while compiled Windows `.exe`, Android `.apk`/`.aab`, and Web WASM/WebGPU player binaries require implementing their platform renderer backends in future updates.
4. **Skeletal Rig Animation:** Animation Studio keyframe timelines and skeletal glTF skinning are not yet implemented.
5. **Online Multiplayer:** Single-player + AI opponents are implemented; authoritative online multiplayer networking is not yet implemented.
