# Asset Licenses and Online Providers

## 1. Provenance & Attribution Manifest
Every `.zreproj` package maintains `Licenses/ATTRIBUTION.json`, and every exported `Builds/RuntimeBundle/Licenses/ATTRIBUTION.json` preserves asset attribution (`assetGuid`, `name`, `provider`, `sourceUrl`, `license`, `attribution`).

## 2. Integrated Toolbox Providers (v0.2.0)

| Provider | Status in v0.2.0 | License / Terms | Notes |
| --- | --- | --- | --- |
| **My Files (iPadOS)** | **Implemented** | User-owned | Imports `.glb` & `.gltf` via `UIDocumentPickerViewController` with embedded baseColor texture decoding. Originals preserved in `Assets/Originals/`. |
| **Poly Haven** | **Implemented** | CC0 1.0 | Live `https://api.polyhaven.com/assets?t=models` & `/files/<id>` with custom `User-Agent` and `"Powered by Poly Haven"` credit. |
| **ambientCG (v3)** | **Implemented** | CC0 1.0 | Live `https://ambientCG.com/api/v3/assets` search & preview with graceful timeout/offline error messages. |
| **Kenney** | **Implemented (Official Links)** | CC0 1.0 | Direct links to official CC0 packs (`kenney.nl/assets/*`) for download & import via `My Files`. |
| **Sketchfab** | **Implemented (Keychain Auth)** | Creative Commons (per-model) | Stores user API/OAuth token in iPadOS Keychain (`Security.framework`) with instant Disconnect/Clear; searches downloadable models respecting creator licenses. |
