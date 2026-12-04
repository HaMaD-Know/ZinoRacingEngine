# MCP Integration (ZRE AI Bridge) — Architecture & Plan

- **Status:** Planned for Phase 13 (not active in v0.1.0; `Info.plist` includes `NSLocalNetworkUsageDescription` for future foreground local-network pairing).
- **Transport:** Official MCP Streamable HTTP over same-Wi-Fi local network while ZRE is active in the foreground on iPad.
- **Security Design:**
  - One-time pairing code / QR handshake issuing per-client scoped bearer tokens stored in Keychain.
  - Default read-only scope (`zre.get_status`, `zre.get_project_info`, `zre.list_scenes`, `zre.get_scene_tree`, `zre.get_logs`).
  - Write scopes (`zre.create_object`, `zre.update_transform`, `zre.update_vehicle_tuning`, etc.) route through the same `CommandStack` transaction layer as native touch/UI edits so undo/redo and autosave stay consistent.
  - Destructive calls (`zre.delete_object`, `zre.request_build`) require explicit confirmation inside ZRE on iPad.
  - Inspectable audit log with instant client revoke and server pause controls.
