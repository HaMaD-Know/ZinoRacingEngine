# MCP Integration (ZRE AI Bridge)

- **Status:** Implemented in `v0.2.0` (`Apple/ZREApp/Services/ZREMCPServer.swift`, `Apple/ZREApp/Views/MCPBridgeView.swift`).
- **Transport:** Native `Network.framework` (`NWListener`) Streamable HTTP (`POST /mcp`), supporting `MCP-Protocol-Version: 2026-07-28` and `2025-03-26`.
- **Availability:** Off by default. Runs only while ZRE is in the foreground on local Wi-Fi.
- **Security Controls:**
  - Cryptographic Bearer token stored in iPadOS Keychain (`Rotate` and `Revoke` buttons in UI).
  - Read-only by default (`zre.get_status`, `zre.get_scene_tree`, `zre.get_logs`).
  - Write scopes (`Scene Write`, `Track/World Write`, `UI/Blocks Write`) must be explicitly toggled on by the user.
  - Destructive requests (`zre.delete_object`) trigger a native confirmation dialog on the iPad screen before executing.
  - All requests pass through the same `ZREEngineBridge` / `CommandStack` undoable layer and are logged in the inspectable Audit Log.
- **Built-in Self-Test:** Available inside **AI Bridge › Run Protocol Self-Test** to verify `initialize`, `tools/list`, and `zre.get_status`.
