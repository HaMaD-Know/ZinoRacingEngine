# Asset Licenses and Online Providers

## 1. Provenance & Attribution Manifest
Every `.zreproj` package maintains `Licenses/ATTRIBUTION.json` recording for each imported asset:
- `assetGuid`
- `name`
- `provider`
- `sourceUrl`
- `license`
- `attribution`

## 2. Integrated & Planned Toolbox Providers

| Provider | Status in v0.1.0 | License / Terms | Notes |
| --- | --- | --- | --- |
| **My Files (iPadOS)** | **Implemented** | User-owned / user-supplied | Supports `.glb` & `.gltf` via `UIDocumentPickerViewController`. Originals preserved in `Assets/Originals/`. |
| **Poly Haven** | **Implemented** | CC0 1.0 | Uses official `https://api.polyhaven.com/assets?t=models` & `/files/<id>` with custom `User-Agent` and visible `"Powered by Poly Haven"` credit. |
| **ambientCG** | **Adapter Stub (Phase 3)** | CC0 1.0 (API v3) | Marked honestly in UI as scheduled for Phase 3 (Materials/HDRIs). |
| **Kenney** | **Adapter Stub (Phase 3)** | CC0 | Marked honestly in UI; users can download Kenney `.glb` packs and import via `My Files` today. |
| **Sketchfab** | **Adapter Stub (Phase 3)** | Creative Commons (per-model) | Requires official OAuth 2.0 + Download API user authorization; never bypasses creator permissions. |
