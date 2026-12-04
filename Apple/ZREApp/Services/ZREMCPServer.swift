import Foundation
import Network
import Security

struct MCPAuditEntry: Identifiable, Equatable {
    let id = UUID()
    let timestamp: String
    let tool: String
    let allowed: Bool
    let summary: String
}

struct MCPPermissions: Equatable {
    var allowRead: Bool = true
    var allowSceneWrite: Bool = false
    var allowTrackWorldWrite: Bool = false
    var allowUIBlocksWrite: Bool = false
    var allowPlaytest: Bool = false
    var allowDestructiveDelete: Bool = false
}

@MainActor
final class ZREMCPServer: ObservableObject {
    @Published var isRunning: Bool = false
    @Published var port: UInt16 = 7420
    @Published var localIPAddress: String = "127.0.0.1"
    @Published var bearerToken: String = ""
    @Published var permissions = MCPPermissions()
    @Published var auditLog: [MCPAuditEntry] = []
    @Published var pendingDestructiveEntityId: UInt64?
    @Published var pendingDestructiveName: String = ""
    @Published var statusMessage: String = "Stopped (Local MCP Bridge is off by default)."

    weak var store: EditorStore?
    private var listener: NWListener?
    private let queue = DispatchQueue(label: "com.zinoracing.zre.mcp")
    private let keychainService = "com.zinoracing.zre.mcp"
    private let keychainAccount = "bearer_token"

    init() {
        if let existing = loadTokenFromKeychain(), !existing.isEmpty {
            bearerToken = existing
        } else {
            bearerToken = generateAndStoreToken()
        }
        localIPAddress = Self.detectLocalWiFiIP() ?? "127.0.0.1"
    }

    var endpointURLString: String {
        "http://\(localIPAddress):\(port)/mcp"
    }

    func rotateToken() {
        bearerToken = generateAndStoreToken()
        appendAudit(tool: "security.rotate_token", allowed: true, summary: "Issued new Keychain bearer token")
    }

    func revokeAndStop() {
        stop()
        deleteTokenFromKeychain()
        bearerToken = generateAndStoreToken()
        appendAudit(tool: "security.revoke", allowed: true, summary: "Revoked previous token and stopped server")
    }

    func start() {
        guard !isRunning else { return }
        localIPAddress = Self.detectLocalWiFiIP() ?? "127.0.0.1"
        do {
            let params = NWParameters.tcp
            params.allowLocalEndpointReuse = true
            guard let nwPort = NWEndpoint.Port(rawValue: port) else { return }
            let l = try NWListener(using: params, on: nwPort)
            l.stateUpdateHandler = { [weak self] st in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    switch st {
                    case .ready:
                        self.isRunning = true
                        self.statusMessage = "Listening on \(self.endpointURLString) (foreground only)"
                    case .failed(let err):
                        self.isRunning = false
                        self.statusMessage = "Failed: \(err.localizedDescription)"
                    case .cancelled:
                        self.isRunning = false
                        self.statusMessage = "Stopped"
                    default:
                        break
                    }
                }
            }
            l.newConnectionHandler = { [weak self] conn in
                self?.handleConnection(conn)
            }
            l.start(queue: queue)
            self.listener = l
        } catch {
            statusMessage = "Unable to bind port \(port): \(error.localizedDescription)"
        }
    }

    func stop() {
        listener?.cancel()
        listener = nil
        isRunning = false
        statusMessage = "Stopped"
    }

    func runSelfTest() -> String {
        let initReq = """
        {"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2026-07-28"}}
        """
        let listReq = """
        {"jsonrpc":"2.0","id":2,"method":"tools/list","params":{}}
        """
        let callReq = """
        {"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"zre.get_status","arguments":{}}}
        """
        let r1 = processJsonRpcSync(bodyText: initReq)
        let r2 = processJsonRpcSync(bodyText: listReq)
        let r3 = processJsonRpcSync(bodyText: callReq)
        let ok = r1.contains("2026-07-28") && r2.contains("zre.get_status") && r3.contains("engineVersion")
        appendAudit(tool: "mcp.self_test", allowed: true, summary: ok ? "Protocol & tool discovery passed" : "Self-test mismatch")
        return ok ? "Self-Test PASSED (initialize + tools/list + zre.get_status)" : "Self-Test FAILED"
    }

    func confirmPendingDelete() {
        guard let id = pendingDestructiveEntityId, let store else { return }
        _ = store.bridge.deleteEntity(id)
        store.refreshAll()
        appendAudit(tool: "zre.delete_object", allowed: true, summary: "Confirmed delete entity #\(id)")
        pendingDestructiveEntityId = nil
        pendingDestructiveName = ""
    }

    func denyPendingDelete() {
        appendAudit(tool: "zre.delete_object", allowed: false, summary: "Denied delete by user")
        pendingDestructiveEntityId = nil
        pendingDestructiveName = ""
    }

    // MARK: - HTTP + Streamable MCP Handler

    private nonisolated func handleConnection(_ conn: NWConnection) {
        conn.start(queue: queue)
        conn.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, _, err in
            guard let self, let data, err == nil,
                  let raw = String(data: data, encoding: .utf8) else {
                conn.cancel()
                return
            }
            Task { @MainActor in
                let httpResponse = self.handleRawHttp(raw)
                let outData = Data(httpResponse.utf8)
                conn.send(content: outData, completion: .contentProcessed { _ in
                    conn.cancel()
                })
            }
        }
    }

    private func handleRawHttp(_ raw: String) -> String {
        guard let sep = raw.range(of: "\r\n\r\n") else {
            return httpReply(status: "400 Bad Request", body: "{\"error\":\"Malformed HTTP\"}")
        }
        let headerPart = String(raw[..<sep.lowerBound])
        let bodyPart = String(raw[sep.upperBound...])
        let lines = headerPart.components(separatedBy: "\r\n")
        guard let requestLine = lines.first else {
            return httpReply(status: "400 Bad Request", body: "{\"error\":\"Missing request line\"}")
        }
        let parts = requestLine.split(separator: " ")
        let method = parts.first.map(String.init) ?? ""
        let path = parts.count > 1 ? String(parts[1]) : "/"

        if method != "POST" || path != "/mcp" {
            return httpReply(status: "404 Not Found", body: "{\"error\":\"Use POST /mcp\"}")
        }

        var authHeader = ""
        var protoHeader = ""
        for line in lines.dropFirst() {
            if let colon = line.firstIndex(of: ":") {
                let k = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
                let v = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                if k == "authorization" { authHeader = v }
                if k == "mcp-protocol-version" { protoHeader = v }
            }
        }

        if authHeader != "Bearer \(bearerToken)" {
            appendAudit(tool: "auth", allowed: false, summary: "Rejected unauthorized MCP request")
            return httpReply(status: "401 Unauthorized", body: "{\"error\":\"Invalid or missing Bearer token\"}")
        }

        if !protoHeader.isEmpty && protoHeader != "2026-07-28" && protoHeader != "2025-03-26" {
            return httpReply(status: "400 Bad Request", body: "{\"error\":\"Unsupported MCP-Protocol-Version\"}")
        }

        let rpcOut = processJsonRpcSync(bodyText: bodyPart)
        return httpReply(status: "200 OK", body: rpcOut)
    }

    private func httpReply(status: String, body: String) -> String {
        let len = body.utf8.count
        return "HTTP/1.1 \(status)\r\nContent-Type: application/json\r\nMCP-Protocol-Version: 2026-07-28\r\nContent-Length: \(len)\r\nConnection: close\r\n\r\n\(body)"
    }

    private func processJsonRpcSync(bodyText: String) -> String {
        guard let data = bodyText.data(using: .utf8),
              let req = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return "{\"jsonrpc\":\"2.0\",\"id\":null,\"error\":{\"code\":-32700,\"message\":\"Parse error\"}}"
        }
        let id = req["id"] ?? NSNull()
        let method = (req["method"] as? String) ?? ""
        let params = (req["params"] as? [String: Any]) ?? [:]

        switch method {
        case "initialize":
            let res: [String: Any] = [
                "protocolVersion": "2026-07-28",
                "serverInfo": ["name": "ZRE AI Bridge", "version": "0.2.0"],
                "capabilities": ["tools": [:], "resources": [:]]
            ]
            return jsonRpcSuccess(id: id, result: res)

        case "tools/list":
            let tools: [[String: Any]] = [
                ["name": "zre.get_status", "description": "Get ZRE engine and active project status", "inputSchema": ["type": "object", "properties": [:]]],
                ["name": "zre.get_scene_tree", "description": "List all entities in the active scene", "inputSchema": ["type": "object", "properties": [:]]],
                ["name": "zre.get_logs", "description": "Read recent ZRE engine logs", "inputSchema": ["type": "object", "properties": [:]]],
                ["name": "zre.create_object", "description": "Create primitive/car entity (requires Scene Write)", "inputSchema": ["type": "object", "properties": ["kind": ["type": "string"], "name": ["type": "string"]]]],
                ["name": "zre.update_transform", "description": "Move/rotate/scale an entity (requires Scene Write)", "inputSchema": ["type": "object", "properties": ["id": ["type": "integer"], "x": ["type": "number"], "y": ["type": "number"], "z": ["type": "number"]]]],
                ["name": "zre.apply_weather", "description": "Change world weather preset (requires Track/World Write)", "inputSchema": ["type": "object", "properties": ["preset": ["type": "string"]]]],
                ["name": "zre.delete_object", "description": "Request entity deletion (requires explicit iPad confirmation)", "inputSchema": ["type": "object", "properties": ["id": ["type": "integer"]]]],
                ["name": "zre.save_project", "description": "Save current .zreproj project", "inputSchema": ["type": "object", "properties": [:]]]
            ]
            return jsonRpcSuccess(id: id, result: ["tools": tools])

        case "resources/list":
            return jsonRpcSuccess(id: id, result: ["resources": [
                ["uri": "zre://project/info", "name": "Project Info", "mimeType": "application/json"],
                ["uri": "zre://scene/tree", "name": "Scene Tree", "mimeType": "application/json"]
            ]])

        case "tools/call":
            let toolName = (params["name"] as? String) ?? ""
            let args = (params["arguments"] as? [String: Any]) ?? [:]
            return handleToolCall(id: id, name: toolName, args: args)

        default:
            return "{\"jsonrpc\":\"2.0\",\"id\":\(encodeId(id)),\"error\":{\"code\":-32601,\"message\":\"Method not found: \(method)\"}}"
        }
    }

    private func handleToolCall(id: Any, name: String, args: [String: Any]) -> String {
        guard let store else {
            return jsonRpcToolText(id: id, text: "No active EditorStore", isError: true)
        }
        switch name {
        case "zre.get_status":
            let info: [String: Any] = [
                "engineVersion": "0.2.0",
                "project": store.currentProject?.name ?? "None",
                "entityCount": store.entities.count,
                "isPlaying": store.isPlaying,
                "isDirty": store.isDirty
            ]
            appendAudit(tool: name, allowed: true, summary: "Read status")
            return jsonRpcToolJson(id: id, obj: info)

        case "zre.get_scene_tree":
            let summary = store.entities.map { ["id": $0.id, "name": $0.name, "pos": $0.transform.position] as [String: Any] }
            appendAudit(tool: name, allowed: true, summary: "Listed \(summary.count) entities")
            return jsonRpcToolJson(id: id, obj: ["entities": summary])

        case "zre.get_logs":
            let recent = store.logs.suffix(20).map { "[\($0.level)] [\($0.category)] \($0.message)" }
            appendAudit(tool: name, allowed: true, summary: "Read \(recent.count) logs")
            return jsonRpcToolJson(id: id, obj: ["logs": recent])

        case "zre.create_object":
            guard permissions.allowSceneWrite else {
                appendAudit(tool: name, allowed: false, summary: "Blocked: Scene Write scope disabled")
                return jsonRpcToolText(id: id, text: "Permission denied: enable Scene Write in ZRE AI Bridge.", isError: true)
            }
            let kind = (args["kind"] as? String) ?? "cube"
            let objName = (args["name"] as? String) ?? ""
            let newId = store.bridge.createPrimitive(kind: kind, name: objName)
            store.refreshAll()
            appendAudit(tool: name, allowed: true, summary: "Created \(kind) id=\(newId)")
            return jsonRpcToolJson(id: id, obj: ["createdId": newId])

        case "zre.update_transform":
            guard permissions.allowSceneWrite else {
                appendAudit(tool: name, allowed: false, summary: "Blocked: Scene Write scope disabled")
                return jsonRpcToolText(id: id, text: "Permission denied: enable Scene Write in ZRE AI Bridge.", isError: true)
            }
            let eid = UInt64((args["id"] as? NSNumber)?.uint64Value ?? 0)
            guard let ent = store.entities.first(where: { $0.id == eid }) else {
                return jsonRpcToolText(id: id, text: "Entity \(eid) not found", isError: true)
            }
            let px = (args["x"] as? NSNumber)?.floatValue ?? ent.transform.position[0]
            let py = (args["y"] as? NSNumber)?.floatValue ?? ent.transform.position[1]
            let pz = (args["z"] as? NSNumber)?.floatValue ?? ent.transform.position[2]
            _ = store.bridge.setTransform(
                eid,
                position: SIMD3<Float>(px, py, pz),
                rotationDeg: SIMD3<Float>(ent.transform.rotationDeg[0], ent.transform.rotationDeg[1], ent.transform.rotationDeg[2]),
                scale: SIMD3<Float>(ent.transform.scale[0], ent.transform.scale[1], ent.transform.scale[2]),
                recordUndo: true
            )
            store.refreshSceneState()
            appendAudit(tool: name, allowed: true, summary: "Moved entity #\(eid)")
            return jsonRpcToolJson(id: id, obj: ["updatedId": eid])

        case "zre.apply_weather":
            guard permissions.allowTrackWorldWrite else {
                appendAudit(tool: name, allowed: false, summary: "Blocked: Track/World Write disabled")
                return jsonRpcToolText(id: id, text: "Permission denied: enable Track/World Write in ZRE AI Bridge.", isError: true)
            }
            let preset = (args["preset"] as? String) ?? "Clear"
            store.applyWeather(preset)
            appendAudit(tool: name, allowed: true, summary: "Weather -> \(preset)")
            return jsonRpcToolJson(id: id, obj: ["weather": preset])

        case "zre.delete_object":
            let eid = UInt64((args["id"] as? NSNumber)?.uint64Value ?? 0)
            guard let ent = store.entities.first(where: { $0.id == eid }) else {
                return jsonRpcToolText(id: id, text: "Entity \(eid) not found", isError: true)
            }
            pendingDestructiveEntityId = eid
            pendingDestructiveName = ent.name
            appendAudit(tool: name, allowed: false, summary: "Queued confirmation prompt for #\(eid) (\(ent.name))")
            return jsonRpcToolText(id: id, text: "Confirmation requested on iPad screen for deleting '\(ent.name)' (#\(eid)).", isError: false)

        case "zre.save_project":
            guard permissions.allowSceneWrite else {
                appendAudit(tool: name, allowed: false, summary: "Blocked: Scene Write scope disabled")
                return jsonRpcToolText(id: id, text: "Permission denied: enable Scene Write.", isError: true)
            }
            store.saveProject()
            appendAudit(tool: name, allowed: true, summary: "Saved project")
            return jsonRpcToolText(id: id, text: "Project saved.", isError: false)

        default:
            return jsonRpcToolText(id: id, text: "Unknown tool: \(name)", isError: true)
        }
    }

    private func jsonRpcSuccess(id: Any, result: [String: Any]) -> String {
        let payload: [String: Any] = ["jsonrpc": "2.0", "id": id, "result": result]
        if let d = try? JSONSerialization.data(withJSONObject: payload), let s = String(data: d, encoding: .utf8) {
            return s
        }
        return "{\"jsonrpc\":\"2.0\",\"id\":null,\"result\":{}}"
    }

    private func jsonRpcToolJson(id: Any, obj: [String: Any]) -> String {
        let text = (try? JSONSerialization.data(withJSONObject: obj)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        return jsonRpcToolText(id: id, text: text, isError: false)
    }

    private func jsonRpcToolText(id: Any, text: String, isError: Bool) -> String {
        return jsonRpcSuccess(id: id, result: [
            "content": [["type": "text", "text": text]],
            "isError": isError
        ])
    }

    private func encodeId(_ id: Any) -> String {
        if let n = id as? Int { return "\(n)" }
        if let s = id as? String { return "\"\(s)\"" }
        return "null"
    }

    private func appendAudit(tool: String, allowed: Bool, summary: String) {
        let fmt = DateFormatter()
        fmt.dateFormat = "HH:mm:ss"
        let entry = MCPAuditEntry(timestamp: fmt.string(from: Date()), tool: tool, allowed: allowed, summary: summary)
        auditLog.append(entry)
        if auditLog.count > 100 { auditLog.removeFirst(25) }
    }

    // MARK: - Keychain & Wi-Fi IP Helpers

    private func generateAndStoreToken() -> String {
        var bytes = [UInt8](repeating: 0, count: 24)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        let token = "zre_" + bytes.map { String(format: "%02x", $0) }.joined()
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount
        ]
        SecItemDelete(query as CFDictionary)
        var attrs = query
        attrs[kSecValueData as String] = Data(token.utf8)
        SecItemAdd(attrs as CFDictionary, nil)
        return token
    }

    private func loadTokenFromKeychain() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var ref: AnyObject?
        if SecItemCopyMatching(query as CFDictionary, &ref) == errSecSuccess, let d = ref as? Data {
            return String(data: d, encoding: .utf8)
        }
        return nil
    }

    private func deleteTokenFromKeychain() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount
        ]
        SecItemDelete(query as CFDictionary)
    }

    private static func detectLocalWiFiIP() -> String? {
        var address: String?
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let firstAddr = ifaddr else { return nil }
        defer { freeifaddrs(ifaddr) }
        for ptr in sequence(first: firstAddr, next: { $0.pointee.ifa_next }) {
            let interface = ptr.pointee
            let addrFamily = interface.ifa_addr.pointee.sa_family
            if addrFamily == UInt8(AF_INET) {
                let name = String(cString: interface.ifa_name)
                if name == "en0" || name == "en1" {
                    var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    getnameinfo(interface.ifa_addr, socklen_t(interface.ifa_addr.pointee.sa_len),
                                &hostname, socklen_t(hostname.count), nil, socklen_t(0), NI_NUMERICHOST)
                    address = String(cString: hostname)
                    break
                }
            }
        }
        return address
    }
}
