import Foundation

struct ToolboxAssetItem: Identifiable, Hashable {
    var id: String
    var title: String
    var provider: String
    var creator: String
    var license: String
    var sourceUrl: String
    var thumbnailUrl: URL?
    var categories: [String]
}

enum ToolboxProviderKind: String, CaseIterable, Identifiable {
    case polyHaven = "Poly Haven"
    case ambientCG = "ambientCG"
    case kenney = "Kenney"
    case sketchfab = "Sketchfab"

    var id: String { rawValue }
}

final class ToolboxService: ObservableObject {
    @Published var selectedProvider: ToolboxProviderKind = .polyHaven
    @Published var query: String = ""
    @Published var results: [ToolboxAssetItem] = []
    @Published var isLoading: Bool = false
    @Published var statusMessage: String = "Search CC0 3D models from Poly Haven."
    @Published var downloadingAssetId: String?

    private let userAgent = "ZinoRacingEngine/0.1.0 (iPadOS; https://github.com/HaMaD-Know/ZinoRacingEngine)"

    @MainActor
    func search() async {
        switch selectedProvider {
        case .polyHaven:
            await searchPolyHaven()
        case .ambientCG:
            results = []
            statusMessage = "ambientCG API v3 adapter is scheduled for Phase 3 (Materials/HDRIs). No fabricated catalog shown."
        case .kenney:
            results = []
            statusMessage = "Kenney official pack browser is scheduled for Phase 3 (use My Files to import downloaded Kenney GLB packs today)."
        case .sketchfab:
            results = []
            statusMessage = "Sketchfab Download API requires user OAuth 2.0 sign-in (Phase 3)."
        }
    }

    @MainActor
    private func searchPolyHaven() async {
        isLoading = true
        statusMessage = "Fetching Poly Haven model catalog..."
        defer { isLoading = false }

        guard let url = URL(string: "https://api.polyhaven.com/assets?t=models") else { return }
        var req = URLRequest(url: url)
        req.timeoutInterval = 15
        req.setValue(userAgent, forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            if let http = response as? HTTPURLResponse, http.statusCode != 200 {
                statusMessage = "Poly Haven API returned HTTP \(http.statusCode)."
                return
            }
            guard let dict = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                statusMessage = "Unexpected response format from Poly Haven."
                return
            }

            let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            var items: [ToolboxAssetItem] = []

            for (assetId, rawVal) in dict {
                guard let obj = rawVal as? [String: Any] else { continue }
                let name = (obj["name"] as? String) ?? assetId
                let cats = (obj["categories"] as? [String]) ?? []
                let tags = (obj["tags"] as? [String]) ?? []
                let authorsDict = (obj["authors"] as? [String: Any]) ?? [:]
                let creator = authorsDict.keys.sorted().joined(separator: ", ")

                if !needle.isEmpty {
                    let hay = (name + " " + assetId + " " + cats.joined(separator: " ") + " " + tags.joined(separator: " ")).lowercased()
                    if !hay.contains(needle) { continue }
                }

                let thumb = URL(string: "https://cdn.polyhaven.com/asset_img/thumbs/\(assetId).png?width=256")
                items.append(ToolboxAssetItem(
                    id: assetId,
                    title: name,
                    provider: "Poly Haven",
                    creator: creator.isEmpty ? "Poly Haven" : creator,
                    license: "CC0 1.0",
                    sourceUrl: "https://polyhaven.com/a/\(assetId)",
                    thumbnailUrl: thumb,
                    categories: cats
                ))
            }

            items.sort { $0.title < $1.title }
            results = Array(items.prefix(40))
            statusMessage = results.isEmpty
                ? "No Poly Haven models matched '\(query)'."
                : "Showing \(results.count) CC0 models — Powered by Poly Haven."
        } catch {
            statusMessage = "Poly Haven unreachable: \(error.localizedDescription)"
        }
    }

    @MainActor
    func downloadAndImportPolyHavenModel(_ item: ToolboxAssetItem, bridge: ZREEngineBridge, projectDir: String) async -> ZREImportResultModel {
        downloadingAssetId = item.id
        defer { downloadingAssetId = nil }

        guard let filesURL = URL(string: "https://api.polyhaven.com/files/\(item.id)") else {
            return ZREImportResultModel(success: false, error: "Invalid asset ID")
        }

        var req = URLRequest(url: filesURL)
        req.timeoutInterval = 15
        req.setValue(userAgent, forHTTPHeaderField: "User-Agent")

        do {
            let (data, _) = try await URLSession.shared.data(for: req)
            guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                return ZREImportResultModel(success: false, error: "Invalid Poly Haven files manifest")
            }

            // Look for glb or gltf 1k variant first to stay within iPad memory budget
            var downloadURLStr: String?
            var ext = "glb"
            if let glbDict = root["glb"] as? [String: Any] {
                for resKey in ["1k", "2k", "4k"] {
                    if let res = glbDict[resKey] as? [String: Any],
                       let inner = res["glb"] as? [String: Any],
                       let u = inner["url"] as? String {
                        downloadURLStr = u
                        ext = "glb"
                        break
                    }
                }
            }
            if downloadURLStr == nil, let gltfDict = root["gltf"] as? [String: Any] {
                for resKey in ["1k", "2k", "4k"] {
                    if let res = gltfDict[resKey] as? [String: Any],
                       let inner = res["gltf"] as? [String: Any],
                       let u = inner["url"] as? String {
                        downloadURLStr = u
                        ext = "gltf"
                        break
                    }
                }
            }

            guard let dlStr = downloadURLStr, let dlURL = URL(string: dlStr) else {
                return ZREImportResultModel(success: false, error: "No GLB/glTF variant published for \(item.title)")
            }

            var dlReq = URLRequest(url: dlURL)
            dlReq.timeoutInterval = 45
            dlReq.setValue(userAgent, forHTTPHeaderField: "User-Agent")
            let (fileData, _) = try await URLSession.shared.data(for: dlReq)

            let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("\(item.id).\(ext)")
            try fileData.write(to: tempURL, options: .atomic)
            defer { try? FileManager.default.removeItem(at: tempURL) }

            let res = bridge.importAsset(
                path: tempURL.path,
                provider: "Poly Haven",
                sourceUrl: item.sourceUrl,
                license: item.license,
                attribution: "\(item.title) by \(item.creator) via Poly Haven (CC0)"
            )
            if res.success, let guid = res.guid, let relThumb = res.relativeThumbnailPath {
                let thumbURL = URL(fileURLWithPath: projectDir).appendingPathComponent(relThumb)
                AssetImportService.generateMeshThumbnail(meshKey: "asset:\(guid)", bridge: bridge, outputURL: thumbURL)
            }
            return res
        } catch {
            return ZREImportResultModel(success: false, error: "Download failed: \(error.localizedDescription)")
        }
    }
}
