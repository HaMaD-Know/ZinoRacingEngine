# ZRE Security Model

## 1. Credential & Secret Handling
- No Apple signing certificates, provisioning profiles, API keys, or OAuth tokens are stored in source control, `.zreproj` manifests, or logs.
- GitHub Actions signed builds inject `.p12` and `.mobileprovision` into an ephemeral per-job keychain (`build.keychain-db`) and delete both the keychain and temporary files at the end of the job.
- Future provider OAuth tokens (Sketchfab) and AI API keys will be stored in iPadOS Keychain with explicit revoke/disconnect controls.

## 2. Sandboxed File Access & Asset Validation
- iPadOS file imports use `UIDocumentPickerViewController` with scoped `startAccessingSecurityScopedResource()` / `stopAccessingSecurityScopedResource()` lifetime.
- `GltfLoader` validates actual binary signatures (`0x46546C67` for `.glb`, JSON `asset.version` for `.gltf`) rather than trusting file extensions.
- Originals are copied into `Assets/Originals/` without modifying the user's source file in iPad Files.

## 3. Network & MCP Boundaries (Planned Phase 13)
- `NSLocalNetworkUsageDescription` is declared in `Info.plist` exclusively for the upcoming ZRE AI Bridge local MCP server.
- No network listener is started in v0.1.0; when Phase 13 ships, the MCP server will bind to local Wi-Fi only while ZRE is foregrounded, require one-time pairing + scoped per-client tokens, default to read-only, and require explicit in-app confirmation for destructive operations.
- No arbitrary shell execution or unrestricted filesystem access is exposed anywhere in the app or core.
