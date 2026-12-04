import Foundation
import Security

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
    case ambientCG = "ambientCG (v3)"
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
    @Published var sketchfabConnected: Bool = false

    private let userAgent = "ZinoRacingEngine/0.2.0 (iPadOS; https://github.com/HaMaD-Know/ZinoRacingEngine)"
    private let keychainService = "com.zinoracing.zre.sketchfab"
    private let keychainAccount = "oauth_access_token"

    init() {
        sketchfabConnected = loadSketchfabToken() != nil
    }

    @MainActor
    func search() async {
        switch selectedProvider {
        case .polyHaven:
            await searchPolyHaven()
        case .ambientCG:
            await searchAmbientCGv3()
        case .kenney:
            showKenneyCatalogInfo()
        case .sketchfab:
            await searchSketchfab()
        }
    }

    // MARK: - Poly Haven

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

    // MARK: - ambientCG API v3

    @MainActor
    private func searchAmbientCGv3() async {
        isLoading = true
        statusMessage = "Querying ambientCG API v3..."
        defer { isLoading = false }

        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        var comps = URLComponents(string: "https://ambientCG.com/api/v3/assets")!
        comps.queryItems = [
            URLQueryItem(name: "limit", value: "25"),
            URLQueryItem(name: "type", value: "3DModel,Material")
        ]
        if !q.isEmpty {
            comps.queryItems?.append(URLQueryItem(name: "q", value: q))
        }
        guard let url = comps.url else { return }

        var req = URLRequest(url: url)
        req.timeoutInterval = 12
        req.setValue(userAgent, forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            if let http = response as? HTTPURLResponse, http.statusCode != 200 {
                statusMessage = "ambientCG API v3 returned HTTP \(http.statusCode)."
                return
            }
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let found = json["foundAssets"] as? [[String: Any]] else {
                statusMessage = "Unexpected response from ambientCG API v3."
                return
            }

            var items: [ToolboxAssetItem] = []
            for a in found {
                let id = (a["assetId"] as? String) ?? UUID().uuidString
                let dt = (a["dataType"] as? String) ?? "Asset"
                let tags = (a["tags"] as? [String]) ?? []
                let previewDict = a["previewImage"] as? [String: Any]
                let thumbStr = (previewDict?["256-PNG"] as? String) ?? (previewDict?["128-PNG"] as? String)
                items.append(ToolboxAssetItem(
                    id: id,
                    title: "\(id) (\(dt))",
                    provider: "ambientCG",
                    creator: "ambientCG",
                    license: "CC0 1.0",
                    sourceUrl: "https://ambientcg.com/view?id=\(id)",
                    thumbnailUrl: thumbStr.flatMap { URL(string: $0) },
                    categories: tags
                ))
            }
            results = items
            statusMessage = items.isEmpty ? "No ambientCG v3 assets matched." : "Showing \(items.count) CC0 assets via ambientCG API v3."
        } catch {
            results = []
            statusMessage = "ambientCG API v3 unavailable: \(error.localizedDescription)"
        }
    }

    // MARK: - Kenney

    @MainActor
    private func showKenneyCatalogInfo() {
        results = [
            ToolboxAssetItem(
                id: "kenney-racing-kit",
                title: "Kenney Racing Kit (CC0)",
                provider: "Kenney",
                creator: "Kenney.nl",
                license: "CC0 1.0",
                sourceUrl: "https://kenney.nl/assets/racing-kit",
                thumbnailUrl: nil,
                categories: ["Racing", "Tracks", "Vehicles"]
            ),
            ToolboxAssetItem(
                id: "kenney-car-kit",
                title: "Kenney Car Kit (CC0)",
                provider: "Kenney",
                creator: "Kenney.nl",
                license: "CC0 1.0",
                sourceUrl: "https://kenney.nl/assets/car-kit",
                thumbnailUrl: nil,
                categories: ["Vehicles"]
            )
        ]
        statusMessage = "Kenney does not publish an open REST download API; open the official CC0 page to download packs and import .glb via My Files."
    }

    // MARK: - Sketchfab Data API + Keychain Token

    @MainActor
    private func searchSketchfab() async {
        guard let token = loadSketchfabToken(), !token.isEmpty else {
            results = []
            statusMessage = "Sketchfab requires your authorized OAuth / personal API token (stored in Keychain) to query downloadable models."
            return
        }

        isLoading = true
        statusMessage = "Searching downloadable Sketchfab models..."
        defer { isLoading = false }

        var comps = URLComponents(string: "https://api.sketchfab.com/v3/search")!
        comps.queryItems = [
            URLQueryItem(name: "type", value: "models"),
            URLQueryItem(name: "downloadable", value: "true"),
            URLQueryItem(name: "q", value: query.isEmpty ? "race car" : query)
        ]
        var req = URLRequest(url: comps.url!)
        req.timeoutInterval = 15
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            if let http = response as? HTTPURLResponse, http.statusCode != 200 {
                statusMessage = "Sketchfab API returned HTTP \(http.statusCode)."
                return
            }
            guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let arr = root["results"] as? [[String: Any]] else {
                statusMessage = "Unexpected Sketchfab response."
                return
            }
            results = arr.prefix(25).map { r in
                let uid = (r["uid"] as? String) ?? ""
                let name = (r["name"] as? String) ?? uid
                let user = ((r["user"] as? [String: Any])?["displayName"] as? String) ?? "Sketchfab Creator"
                let lic = ((r["license"] as? [String: Any])?["label"] as? String) ?? "Creative Commons"
                let viewer = (r["viewerUrl"] as? String) ?? "https://sketchfab.com/3d-models/\(uid)"
                return ToolboxAssetItem(
                    id: uid,
                    title: name,
                    provider: "Sketchfab",
                    creator: user,
                    license: lic,
                    sourceUrl: viewer,
                    thumbnailUrl: nil,
                    categories: []
                )
            }
            statusMessage = "Showing \(results.count) downloadable Sketchfab models (respect creator licenses)."
        } catch {
            statusMessage = "Sketchfab request failed: \(error.localizedDescription)"
        }
    }

    func saveSketchfabToken(_ token: String) {
        let data = Data(token.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount
        ]
        SecItemDelete(query as CFDictionary)
        var attrs = query
        attrs[kSecValueData as String] = data
        SecItemAdd(attrs as CFDictionary, nil)
        DispatchQueue.main.async { self.sketchfabConnected = !token.isEmpty }
    }

    func clearSketchfabToken() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount
        ]
        SecItemDelete(query as CFDictionary)
        DispatchQueue.main.async {
            self.sketchfabConnected = false
            if self.selectedProvider == .sketchfab { self.results = [] }
        }
    }

    func loadSketchfabToken() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var ref: AnyObject?
        if SecItemCopyMatching(query as CFDictionary, &ref) == errSecSuccess,
           let data = ref as? Data {
            return String(data: data, encoding: .utf8)
        }
        return nil
    }
}
