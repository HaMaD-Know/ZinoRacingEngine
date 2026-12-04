import SwiftUI

struct BlocksStudioView: View {
    @ObservedObject var store: EditorStore
    @State private var searchText = ""
    @State private var selectedNodeId: String?
    @State private var connectSourceId: String?

    private let blockCatalog: [(kind: String, cat: String, title: String, params: [String: String])] = [
        ("OnRaceStart", "Events", "When Race Starts", [:]),
        ("OnCheckpoint", "Events", "When Checkpoint Reached", [:]),
        ("OnLapComplete", "Events", "When Lap Completed", [:]),
        ("OnRaceFinish", "Events", "When Race Finishes", [:]),
        ("OnSpeedAbove", "Events", "When Speed > 130 km/h", ["threshold": "130"]),
        ("PlayAudio", "Audio", "Play Lap Chime", ["cue": "lap_chime"]),
        ("ShowToast", "UI", "Show Banner Message", ["message": "GREAT SECTOR!"]),
        ("BoostVehicle", "Vehicles", "Apply +20% Boost", ["factor": "1.20"]),
        ("SetWeather", "Environment", "Change Weather: Rain", ["weather": "Rain"]),
        ("IncrementVar", "Variables", "score += 100", ["var": "score", "amount": "100"]),
        ("CompareVar", "Logic", "If score >= 200", ["var": "score", "op": ">=", "rhs": "200"])
    ]

    var body: some View {
        HStack(spacing: 0) {
            // Left Block Toolbox + Recipes
            VStack(alignment: .leading, spacing: 10) {
                Text("ZRE BLOCKS")
                    .font(.caption.weight(.bold))
                    .foregroundColor(ZRETheme.accentAmber)

                Text("RECIPES")
                    .font(.caption2.weight(.bold))
                    .foregroundColor(ZRETheme.textSecondary)
                ForEach(["Lap Bonus & Chime", "High-Speed Boost", "Dynamic Weather Finale"], id: \.self) { r in
                    Button(r) {
                        selectedNodeId = nil
                        store.loadBlockRecipe(r)
                    }
                    .font(.caption2.weight(.semibold))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(store.blockGraph?.name == r ? ZRETheme.accentRed : ZRETheme.surfaceElevated)
                    .foregroundColor(.white)
                    .cornerRadius(7)
                }

                Divider()
                TextField("Search blocks...", text: $searchText)
                    .textFieldStyle(.roundedBorder)
                    .font(.caption)

                ScrollView {
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(filteredCatalog, id: \.title) { item in
                            Button {
                                addNode(kind: item.kind, cat: item.cat, title: item.title, params: item.params)
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title).font(.caption2.weight(.semibold)).foregroundColor(ZRETheme.textPrimary)
                                    Text(item.cat).font(.caption2).foregroundColor(ZRETheme.accentCyan)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(7)
                                .background(ZRETheme.surfaceElevated)
                                .cornerRadius(7)
                            }
                        }
                    }
                }
            }
            .padding(12)
            .frame(width: 230)
            .background(ZRETheme.panelBg)
            .overlay(Rectangle().fill(ZRETheme.border).frame(width: 1), alignment: .trailing)

            // Center Graph Canvas
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    if let val = store.blockValidation {
                        Label(val.valid ? "Graph Valid" : "\(val.errors.count) Error(s)",
                              systemImage: val.valid ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(val.valid ? ZRETheme.accentGreen : ZRETheme.accentRed)
                    }
                    Spacer()
                    Button("Test OnRaceStart") { store.testBlockEvent("OnRaceStart") }
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(ZRETheme.accentGreen.opacity(0.22)).foregroundColor(ZRETheme.accentGreen).cornerRadius(6)
                    Button("Test OnLapComplete") { store.testBlockEvent("OnLapComplete") }
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(ZRETheme.accentCyan.opacity(0.22)).foregroundColor(ZRETheme.accentCyan).cornerRadius(6)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(ZRETheme.panelHeader)

                ScrollView([.horizontal, .vertical]) {
                    ZStack(alignment: .topLeading) {
                        if let graph = store.blockGraph {
                            // Connection Wires
                            Canvas { context, _ in
                                for c in graph.connections {
                                    if let fromN = graph.nodes.first(where: { $0.id == c.fromNodeId }),
                                       let toN = graph.nodes.first(where: { $0.id == c.toNodeId }) {
                                        let p1 = CGPoint(x: CGFloat(fromN.x) + 190, y: CGFloat(fromN.y) + 32)
                                        let p2 = CGPoint(x: CGFloat(toN.x), y: CGFloat(toN.y) + 32)
                                        var path = Path()
                                        path.move(to: p1)
                                        path.addCurve(to: p2,
                                                      control1: CGPoint(x: p1.x + 50, y: p1.y),
                                                      control2: CGPoint(x: p2.x - 50, y: p2.y))
                                        let wireCol: Color = (c.fromPort == "true") ? ZRETheme.accentGreen : ZRETheme.accentAmber
                                        context.stroke(path, with: .color(wireCol), lineWidth: 2.5)
                                    }
                                }
                            }
                            .frame(width: 1400, height: 750)

                            // Block Nodes
                            ForEach(graph.nodes) { node in
                                nodeCard(node, graph: graph)
                            }
                        }
                    }
                    .frame(width: 1400, height: 750)
                }
                .background(ZRETheme.bgDark)
            }

            // Right Trace + Pseudocode Preview
            VStack(alignment: .leading, spacing: 10) {
                Text("EXECUTION TRACE")
                    .font(.caption.weight(.bold))
                    .foregroundColor(ZRETheme.accentCyan)

                if let trace = store.blockTrace {
                    if !trace.variables.isEmpty {
                        VStack(alignment: .leading, spacing: 3) {
                            ForEach(trace.variables.keys.sorted(), id: \.self) { k in
                                LabeledContent(k, value: trace.variables[k] ?? "")
                                    .font(.caption2.monospacedDigit())
                            }
                        }
                        .padding(8)
                        .background(ZRETheme.surfaceElevated)
                        .cornerRadius(8)
                    }

                    ScrollView {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(trace.trace.suffix(12)) { t in
                                Text("[\(t.event)] \(t.detail)")
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(ZRETheme.textPrimary)
                            }
                        }
                    }
                    .frame(maxHeight: 160)
                }

                Divider()
                Text("PSEUDOCODE PREVIEW")
                    .font(.caption.weight(.bold))
                    .foregroundColor(ZRETheme.accentAmber)
                ScrollView {
                    Text(store.blockPseudocode)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(ZRETheme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(12)
            .frame(width: 280)
            .background(ZRETheme.panelBg)
            .overlay(Rectangle().fill(ZRETheme.border).frame(width: 1), alignment: .leading)
        }
    }

    private var filteredCatalog: [(kind: String, cat: String, title: String, params: [String: String])] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return blockCatalog }
        return blockCatalog.filter { $0.title.lowercased().contains(q) || $0.cat.lowercased().contains(q) }
    }

    private func addNode(kind: String, cat: String, title: String, params: [String: String]) {
        guard var g = store.blockGraph else { return }
        let idx = g.nodes.count + 1
        let n = ZREBlockNodeModel(
            id: "n\(idx)_\(Int.random(in: 10...99))",
            kind: kind, category: cat, title: title,
            x: Float(60 + (idx % 4) * 260),
            y: Float(60 + (idx / 4) * 140),
            params: params
        )
        g.nodes.append(n)
        selectedNodeId = n.id
        store.commitBlockGraph(g)
    }

    private func nodeCard(_ node: ZREBlockNodeModel, graph: ZREBlockGraphModel) -> some View {
        let isSelected = selectedNodeId == node.id
        let isConnectingFrom = connectSourceId == node.id
        let headerColor: Color = (node.category == "Events") ? ZRETheme.accentRed : ZRETheme.accentCyan

        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(node.category.uppercased())
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(.white)
                Spacer()
                Button {
                    if let src = connectSourceId, src != node.id {
                        var u = graph
                        u.connections.append(ZREBlockConnectionModel(id: "c_\(UUID().uuidString.prefix(6))", fromNodeId: src, fromPort: "exec", toNodeId: node.id))
                        connectSourceId = nil
                        store.commitBlockGraph(u)
                    } else {
                        connectSourceId = isConnectingFrom ? nil : node.id
                    }
                } label: {
                    Image(systemName: connectSourceId != nil && !isConnectingFrom ? "arrow.right.circle.fill" : "link")
                        .font(.caption2)
                        .foregroundColor(isConnectingFrom ? ZRETheme.accentAmber : .white)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(headerColor.opacity(0.85))

            Text(node.title)
                .font(.caption2.weight(.semibold))
                .foregroundColor(ZRETheme.textPrimary)
                .padding(.horizontal, 8)
                .padding(.bottom, 6)
        }
        .frame(width: 190)
        .background(ZRETheme.surfaceElevated)
        .cornerRadius(8)
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(isSelected ? ZRETheme.accentAmber : ZRETheme.border, lineWidth: isSelected ? 2 : 1))
        .position(x: CGFloat(node.x) + 95, y: CGFloat(node.y) + 32)
        .onTapGesture {
            selectedNodeId = node.id
        }
        .contextMenu {
            Button("Delete Block", role: .destructive) {
                var u = graph
                u.nodes.removeAll { $0.id == node.id }
                u.connections.removeAll { $0.fromNodeId == node.id || $0.toNodeId == node.id }
                store.commitBlockGraph(u)
            }
        }
    }
}
