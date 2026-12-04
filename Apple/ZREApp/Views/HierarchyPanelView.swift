import SwiftUI

struct HierarchyPanelView: View {
    @ObservedObject var store: EditorStore
    @State private var searchText = ""
    @State private var renamingId: UInt64?
    @State private var renameDraft = ""
    @State private var showPrefabs = true

    private var filteredEntities: [ZREEntityModel] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return store.entities }
        return store.entities.filter { $0.name.lowercased().contains(q) }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("SCENE HIERARCHY")
                    .font(.caption.weight(.bold))
                    .tracking(0.9)
                    .foregroundColor(ZRETheme.textSecondary)
                Spacer()
                Menu {
                    Section("Primitives") {
                        Button("Cube") { store.addPrimitive("cube") }
                        Button("Sphere") { store.addPrimitive("sphere") }
                        Button("Plane") { store.addPrimitive("plane") }
                        Button("Cylinder") { store.addPrimitive("cylinder") }
                        Button("Cone") { store.addPrimitive("cone") }
                    }
                    Section("Racing") {
                        Button("Race Car") { store.addPrimitive("car") }
                        Button("Track Pad") { store.addPrimitive("track_pad") }
                    }
                    Section("Lighting & Camera") {
                        Button("Directional Light") { store.addPrimitive("dir_light") }
                        Button("Point Light") { store.addPrimitive("point_light") }
                        Button("Camera") { store.addPrimitive("camera") }
                        Button("Empty Group") { store.addPrimitive("empty") }
                    }
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                        .foregroundColor(ZRETheme.accentRed)
                        .frame(width: 32, height: 32)
                }
                .disabled(store.isPlaying)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(ZRETheme.panelHeader)

            // Search
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.caption)
                    .foregroundColor(ZRETheme.textSecondary)
                TextField("Filter entities...", text: $searchText)
                    .textFieldStyle(.plain)
                    .font(.caption)
                if !searchText.isEmpty {
                    Button { searchText = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.caption)
                            .foregroundColor(ZRETheme.textSecondary)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(ZRETheme.bgDark.opacity(0.6))
            .overlay(Rectangle().fill(ZRETheme.border).frame(height: 1), alignment: .bottom)

            // Entity List
            ScrollView {
                LazyVStack(spacing: 2) {
                    if searchText.isEmpty {
                        ForEach(orderedHierarchyRows(), id: \.entity.id) { row in
                            entityRow(row.entity, depth: row.depth)
                        }
                    } else {
                        ForEach(filteredEntities) { ent in
                            entityRow(ent, depth: 0)
                        }
                    }
                }
                .padding(6)
            }

            // Prefabs Shelf
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Button {
                        showPrefabs.toggle()
                    } label: {
                        Label("PREFABS (\(store.prefabs.count))", systemImage: showPrefabs ? "chevron.down" : "chevron.right")
                            .font(.caption2.weight(.bold))
                            .foregroundColor(ZRETheme.accentAmber)
                    }
                    Spacer()
                    Button {
                        if let sel = store.selectedEntity {
                            store.saveSelectedAsPrefab(name: sel.name)
                        }
                    } label: {
                        Image(systemName: "square.stack.3d.up.fill")
                            .font(.caption)
                            .foregroundColor(store.selectedEntityId != nil ? ZRETheme.accentCyan : ZRETheme.textSecondary.opacity(0.4))
                    }
                    .disabled(store.selectedEntityId == nil || store.isPlaying)
                }

                if showPrefabs {
                    if store.prefabs.isEmpty {
                        Text("Select an entity and tap Stack to save a prefab.")
                            .font(.caption2)
                            .foregroundColor(ZRETheme.textSecondary)
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(store.prefabs, id: \.self) { name in
                                    Button {
                                        store.instantiatePrefab(name: name)
                                    } label: {
                                        Label(name, systemImage: "cube.box.fill")
                                            .font(.caption2.weight(.medium))
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(ZRETheme.surfaceElevated)
                                            .foregroundColor(ZRETheme.textPrimary)
                                            .cornerRadius(6)
                                    }
                                    .disabled(store.isPlaying)
                                }
                            }
                        }
                    }
                }
            }
            .padding(10)
            .background(ZRETheme.panelHeader.opacity(0.85))
            .overlay(Rectangle().fill(ZRETheme.border).frame(height: 1), alignment: .top)
        }
        .background(ZRETheme.panelBg)
        .overlay(Rectangle().fill(ZRETheme.border).frame(width: 1), alignment: .trailing)
    }

    private func orderedHierarchyRows() -> [(entity: ZREEntityModel, depth: Int)] {
        var result: [(ZREEntityModel, Int)] = []
        let byId = Dictionary(uniqueKeysWithValues: store.entities.map { ($0.id, $0) })

        func visit(parentId: UInt64, depth: Int) {
            for ent in store.entities where ent.parentId == parentId {
                result.append((ent, depth))
                visit(parentId: ent.id, depth: depth + 1)
            }
        }
        visit(parentId: 0, depth: 0)
        // Append orphans if any
        for ent in store.entities where ent.parentId != 0 && byId[ent.parentId] == nil {
            result.append((ent, 0))
        }
        return result
    }

    private func iconName(for ent: ZREEntityModel) -> String {
        if ent.vehicle != nil { return "car.fill" }
        if ent.light != nil { return "sun.max.fill" }
        if ent.camera != nil { return "video.fill" }
        if ent.meshRenderer != nil { return "cube.fill" }
        return "folder.fill"
    }

    private func entityRow(_ ent: ZREEntityModel, depth: Int) -> some View {
        let isSelected = store.selectedEntityId == ent.id
        return HStack(spacing: 6) {
            Spacer().frame(width: CGFloat(depth) * 14)

            Image(systemName: iconName(for: ent))
                .font(.caption)
                .foregroundColor(isSelected ? .white : ZRETheme.accentCyan)

            if renamingId == ent.id {
                TextField("Name", text: $renameDraft, onCommit: {
                    let trimmed = renameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        _ = store.bridge.renameEntity(ent.id, newName: trimmed)
                        store.refreshSceneState()
                    }
                    renamingId = nil
                })
                .textFieldStyle(.roundedBorder)
                .font(.caption)
            } else {
                Text(ent.name)
                    .font(.caption.weight(isSelected ? .semibold : .regular))
                    .foregroundColor(ent.visible ? ZRETheme.textPrimary : ZRETheme.textSecondary.opacity(0.5))
                    .lineLimit(1)
            }

            Spacer()

            Button {
                _ = store.bridge.setEntityFlags(ent.id, visible: !ent.visible, locked: ent.locked)
                store.refreshSceneState()
            } label: {
                Image(systemName: ent.visible ? "eye" : "eye.slash")
                    .font(.caption2)
                    .foregroundColor(ent.visible ? ZRETheme.textSecondary : ZRETheme.accentAmber)
                    .frame(width: 24, height: 24)
            }

            Button {
                _ = store.bridge.setEntityFlags(ent.id, visible: ent.visible, locked: !ent.locked)
                store.refreshSceneState()
            } label: {
                Image(systemName: ent.locked ? "lock.fill" : "lock.open")
                    .font(.caption2)
                    .foregroundColor(ent.locked ? ZRETheme.accentRed : ZRETheme.textSecondary.opacity(0.5))
                    .frame(width: 24, height: 24)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .background(isSelected ? ZRETheme.accentRed.opacity(0.32) : Color.clear)
        .cornerRadius(7)
        .contentShape(Rectangle())
        .onTapGesture {
            store.selectEntity(ent.id)
        }
        .contextMenu {
            Button("Focus in Viewport") {
                store.selectEntity(ent.id)
                store.focusSelected()
            }
            Button("Rename") {
                renameDraft = ent.name
                renamingId = ent.id
            }
            Button("Duplicate") {
                let dupId = store.bridge.duplicateEntity(ent.id)
                if dupId != 0 { store.selectEntity(dupId) }
                store.refreshAll()
            }
            Button("Save as Prefab") {
                store.selectEntity(ent.id)
                store.saveSelectedAsPrefab(name: ent.name)
            }
            if ent.parentId != 0 {
                Button("Unparent to Root") {
                    _ = store.bridge.reparentEntity(ent.id, newParentId: 0)
                    store.refreshAll()
                }
            }
            Divider()
            Button("Delete", role: .destructive) {
                _ = store.bridge.deleteEntity(ent.id)
                store.refreshAll()
            }
        }
    }
}
