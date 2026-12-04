import SwiftUI

struct InspectorPanelView: View {
    @ObservedObject var store: EditorStore
    @State private var propertySearch = ""

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("PROPERTIES / INSPECTOR")
                    .font(.caption.weight(.bold))
                    .tracking(0.9)
                    .foregroundColor(ZRETheme.textSecondary)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(ZRETheme.panelHeader)

            if let ent = store.selectedEntity {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.caption)
                        .foregroundColor(ZRETheme.textSecondary)
                    TextField("Search components...", text: $propertySearch)
                        .textFieldStyle(.plain)
                        .font(.caption)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(ZRETheme.bgDark.opacity(0.6))
                .overlay(Rectangle().fill(ZRETheme.border).frame(height: 1), alignment: .bottom)

                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        identitySection(ent)
                        if matches("transform position rotation scale") {
                            transformSection(ent)
                        }
                        if let mr = ent.meshRenderer, matches("mesh renderer") {
                            meshRendererSection(ent, mr: mr)
                        }
                        if let mat = ent.material, matches("material color metallic roughness clearcoat") {
                            materialSection(ent, mat: mat)
                        }
                        if let veh = ent.vehicle, matches("vehicle car engine brake steer grip drag") {
                            vehicleSection(ent, veh: veh)
                        }
                        if let light = ent.light, matches("light directional point spot intensity") {
                            lightSection(ent, light: light)
                        }
                        if let cam = ent.camera, matches("camera fov clip play") {
                            cameraSection(ent, cam: cam)
                        }
                        if let col = ent.collider, matches("collider box sphere trigger") {
                            colliderSection(ent, col: col)
                        }
                        addComponentMenu(ent)
                    }
                    .padding(12)
                }
            } else {
                VStack(spacing: 10) {
                    Spacer()
                    Image(systemName: "cursorarrow.click.2")
                        .font(.largeTitle)
                        .foregroundColor(ZRETheme.textSecondary)
                    Text("No Entity Selected")
                        .font(.headline)
                        .foregroundColor(ZRETheme.textPrimary)
                    Text("Tap an object in the 3D viewport or select one from the Scene Hierarchy.")
                        .font(.caption)
                        .foregroundColor(ZRETheme.textSecondary)
                        .multilineTextAlignment(.center)
                    Spacer()
                }
                .padding(20)
            }
        }
        .background(ZRETheme.panelBg)
        .overlay(Rectangle().fill(ZRETheme.border).frame(width: 1), alignment: .leading)
    }

    private func matches(_ keywords: String) -> Bool {
        let q = propertySearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return q.isEmpty || keywords.contains(q)
    }

    private func sectionCard<Content: View>(title: String, onRemove: (() -> Void)? = nil, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title.uppercased())
                    .font(.caption2.weight(.bold))
                    .tracking(0.8)
                    .foregroundColor(ZRETheme.accentCyan)
                Spacer()
                if let onRemove {
                    Button(role: .destructive, action: onRemove) {
                        Image(systemName: "trash")
                            .font(.caption2)
                            .foregroundColor(ZRETheme.textSecondary)
                    }
                }
            }
            content()
        }
        .padding(10)
        .background(ZRETheme.surfaceElevated.opacity(0.65))
        .cornerRadius(10)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(ZRETheme.border, lineWidth: 1))
    }

    private func identitySection(_ ent: ZREEntityModel) -> some View {
        sectionCard(title: "Entity") {
            HStack {
                Text("Name").font(.caption).foregroundColor(ZRETheme.textSecondary)
                Spacer()
                TextField("Name", text: Binding(
                    get: { ent.name },
                    set: { val in
                        _ = store.bridge.renameEntity(ent.id, newName: val)
                        store.refreshSceneState()
                    }
                ))
                .textFieldStyle(.roundedBorder)
                .font(.caption)
                .frame(width: 170)
            }
            HStack {
                Text("ID: \(ent.id)").font(.caption2.monospacedDigit()).foregroundColor(ZRETheme.textSecondary)
                Spacer()
                Toggle("Visible", isOn: Binding(
                    get: { ent.visible },
                    set: { v in
                        _ = store.bridge.setEntityFlags(ent.id, visible: v, locked: ent.locked)
                        store.refreshSceneState()
                    }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .scaleEffect(0.75)
            }
        }
    }

    private func transformSection(_ ent: ZREEntityModel) -> some View {
        sectionCard(title: "Transform", onRemove: nil) {
            vec3Row(label: "Pos (m)", values: ent.transform.position) { newPos in
                _ = store.bridge.setTransform(
                    ent.id,
                    position: SIMD3<Float>(newPos[0], newPos[1], newPos[2]),
                    rotationDeg: SIMD3<Float>(ent.transform.rotationDeg[0], ent.transform.rotationDeg[1], ent.transform.rotationDeg[2]),
                    scale: SIMD3<Float>(ent.transform.scale[0], ent.transform.scale[1], ent.transform.scale[2]),
                    recordUndo: true
                )
                store.refreshSceneState()
            }
            vec3Row(label: "Rot (°)", values: ent.transform.rotationDeg) { newRot in
                _ = store.bridge.setTransform(
                    ent.id,
                    position: SIMD3<Float>(ent.transform.position[0], ent.transform.position[1], ent.transform.position[2]),
                    rotationDeg: SIMD3<Float>(newRot[0], newRot[1], newRot[2]),
                    scale: SIMD3<Float>(ent.transform.scale[0], ent.transform.scale[1], ent.transform.scale[2]),
                    recordUndo: true
                )
                store.refreshSceneState()
            }
            vec3Row(label: "Scale", values: ent.transform.scale) { newScale in
                _ = store.bridge.setTransform(
                    ent.id,
                    position: SIMD3<Float>(ent.transform.position[0], ent.transform.position[1], ent.transform.position[2]),
                    rotationDeg: SIMD3<Float>(ent.transform.rotationDeg[0], ent.transform.rotationDeg[1], ent.transform.rotationDeg[2]),
                    scale: SIMD3<Float>(max(newScale[0], 0.01), max(newScale[1], 0.01), max(newScale[2], 0.01)),
                    recordUndo: true
                )
                store.refreshSceneState()
            }
            Button("Reset Transform") {
                _ = store.bridge.setTransform(ent.id, position: .zero, rotationDeg: .zero, scale: SIMD3<Float>(1, 1, 1), recordUndo: true)
                store.refreshSceneState()
            }
            .font(.caption2.weight(.medium))
            .foregroundColor(ZRETheme.accentAmber)
        }
    }

    private func vec3Row(label: String, values: [Float], onChange: @escaping ([Float]) -> Void) -> some View {
        let safe = values.count >= 3 ? values : [0, 0, 0]
        return VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption2).foregroundColor(ZRETheme.textSecondary)
            HStack(spacing: 4) {
                axisField("X", color: .red, value: safe[0]) { onChange([$0, safe[1], safe[2]]) }
                axisField("Y", color: .green, value: safe[1]) { onChange([safe[0], $0, safe[2]]) }
                axisField("Z", color: .blue, value: safe[2]) { onChange([safe[0], safe[1], $0]) }
            }
        }
    }

    private func axisField(_ tag: String, color: Color, value: Float, onCommit: @escaping (Float) -> Void) -> some View {
        HStack(spacing: 3) {
            Text(tag)
                .font(.caption2.weight(.bold))
                .foregroundColor(color)
            TextField("", value: Binding(
                get: { value },
                set: { onCommit($0) }
            ), format: .number.precision(.fractionLength(0...2)))
            .textFieldStyle(.roundedBorder)
            .font(.caption2.monospacedDigit())
            .keyboardType(.numbersAndPunctuation)
        }
    }

    private func meshRendererSection(_ ent: ZREEntityModel, mr: ZREMeshRendererModel) -> some View {
        sectionCard(title: "Mesh Renderer", onRemove: {
            _ = store.bridge.removeComponent(ent.id, type: "meshRenderer")
            store.refreshSceneState()
        }) {
            LabeledContent("Mesh Key", value: mr.meshKey)
                .font(.caption)
        }
    }

    private func materialSection(_ ent: ZREEntityModel, mat: ZREMaterialModel) -> some View {
        let bc = mat.baseColor.count >= 4 ? mat.baseColor : [1, 1, 1, 1]
        let swiftColor = Color(red: Double(bc[0]), green: Double(bc[1]), blue: Double(bc[2]), opacity: Double(bc[3]))
        return sectionCard(title: "Material (PBR)", onRemove: {
            _ = store.bridge.removeComponent(ent.id, type: "material")
            store.refreshSceneState()
        }) {
            ColorPicker("Base Color", selection: Binding(
                get: { swiftColor },
                set: { col in
                    let ui = UIColor(col)
                    var r: CGFloat = 1, g: CGFloat = 1, b: CGFloat = 1, a: CGFloat = 1
                    ui.getRed(&r, green: &g, blue: &b, alpha: &a)
                    _ = store.bridge.setMaterial(ent.id, baseColor: SIMD4<Float>(Float(r), Float(g), Float(b), Float(a)),
                                                 metallic: mat.metallic, roughness: mat.roughness, clearcoat: mat.clearcoat)
                    store.refreshSceneState()
                }
            ))
            .font(.caption)

            sliderRow("Metallic", value: mat.metallic, range: 0...1) { v in
                _ = store.bridge.setMaterial(ent.id, baseColor: SIMD4<Float>(bc[0], bc[1], bc[2], bc[3]),
                                             metallic: v, roughness: mat.roughness, clearcoat: mat.clearcoat)
                store.refreshSceneState()
            }
            sliderRow("Roughness", value: mat.roughness, range: 0.04...1) { v in
                _ = store.bridge.setMaterial(ent.id, baseColor: SIMD4<Float>(bc[0], bc[1], bc[2], bc[3]),
                                             metallic: mat.metallic, roughness: v, clearcoat: mat.clearcoat)
                store.refreshSceneState()
            }
            sliderRow("Clearcoat", value: mat.clearcoat, range: 0...1) { v in
                _ = store.bridge.setMaterial(ent.id, baseColor: SIMD4<Float>(bc[0], bc[1], bc[2], bc[3]),
                                             metallic: mat.metallic, roughness: mat.roughness, clearcoat: v)
                store.refreshSceneState()
            }
        }
    }

    private func vehicleSection(_ ent: ZREEntityModel, veh: ZREVehicleModel) -> some View {
        sectionCard(title: "Vehicle Controller", onRemove: {
            _ = store.bridge.removeComponent(ent.id, type: "vehicle")
            store.refreshSceneState()
        }) {
            LabeledContent("Preset", value: veh.preset).font(.caption)
            sliderRow("Mass (kg)", value: veh.massKg, range: 600...2500) { v in
                var nv = veh; nv.massKg = v
                _ = store.bridge.setVehicle(ent.id, v: nv); store.refreshSceneState()
            }
            sliderRow("Engine Force (N)", value: veh.maxEngineForce, range: 3000...22000) { v in
                var nv = veh; nv.maxEngineForce = v
                _ = store.bridge.setVehicle(ent.id, v: nv); store.refreshSceneState()
            }
            sliderRow("Max Steer (°)", value: veh.maxSteerDeg, range: 15...50) { v in
                var nv = veh; nv.maxSteerDeg = v
                _ = store.bridge.setVehicle(ent.id, v: nv); store.refreshSceneState()
            }
            sliderRow("Tire Grip", value: veh.tireGrip, range: 0.4...2.0) { v in
                var nv = veh; nv.tireGrip = v
                _ = store.bridge.setVehicle(ent.id, v: nv); store.refreshSceneState()
            }
        }
    }

    private func lightSection(_ ent: ZREEntityModel, light: ZRELightModel) -> some View {
        sectionCard(title: "Light", onRemove: {
            _ = store.bridge.removeComponent(ent.id, type: "light")
            store.refreshSceneState()
        }) {
            LabeledContent("Type", value: light.type.capitalized).font(.caption)
            sliderRow("Intensity", value: light.intensity, range: 0.1...8.0) { v in
                var nl = light; nl.intensity = v
                _ = store.bridge.setLight(ent.id, l: nl); store.refreshSceneState()
            }
        }
    }

    private func cameraSection(_ ent: ZREEntityModel, cam: ZRECameraModel) -> some View {
        sectionCard(title: "Camera", onRemove: {
            _ = store.bridge.removeComponent(ent.id, type: "camera")
            store.refreshSceneState()
        }) {
            sliderRow("FOV (°)", value: cam.fovDeg, range: 30...110) { v in
                var nc = cam; nc.fovDeg = v
                _ = store.bridge.setCamera(ent.id, c: nc); store.refreshSceneState()
            }
        }
    }

    private func colliderSection(_ ent: ZREEntityModel, col: ZREColliderModel) -> some View {
        sectionCard(title: "Collider", onRemove: {
            _ = store.bridge.removeComponent(ent.id, type: "collider")
            store.refreshSceneState()
        }) {
            LabeledContent("Shape", value: col.shape.capitalized).font(.caption)
            Toggle("Is Trigger", isOn: Binding(
                get: { col.isTrigger },
                set: { t in
                    var nc = col; nc.isTrigger = t
                    _ = store.bridge.setCollider(ent.id, c: nc); store.refreshSceneState()
                }
            ))
            .font(.caption)
        }
    }

    private func sliderRow(_ title: String, value: Float, range: ClosedRange<Float>, onChange: @escaping (Float) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title).font(.caption2).foregroundColor(ZRETheme.textSecondary)
                Spacer()
                Text(String(format: "%.2f", value)).font(.caption2.monospacedDigit()).foregroundColor(ZRETheme.textPrimary)
            }
            Slider(value: Binding(get: { value }, set: { onChange($0) }), in: range)
                .tint(ZRETheme.accentRed)
        }
    }

    private func addComponentMenu(_ ent: ZREEntityModel) -> some View {
        Menu {
            if ent.meshRenderer == nil { Button("Mesh Renderer") { _ = store.bridge.addComponent(ent.id, type: "meshRenderer"); store.refreshSceneState() } }
            if ent.material == nil { Button("Material (PBR)") { _ = store.bridge.addComponent(ent.id, type: "material"); store.refreshSceneState() } }
            if ent.vehicle == nil { Button("Vehicle Controller") { _ = store.bridge.addComponent(ent.id, type: "vehicle"); store.refreshSceneState() } }
            if ent.collider == nil { Button("Collider") { _ = store.bridge.addComponent(ent.id, type: "collider"); store.refreshSceneState() } }
            if ent.light == nil { Button("Light") { _ = store.bridge.addComponent(ent.id, type: "light"); store.refreshSceneState() } }
            if ent.camera == nil { Button("Camera") { _ = store.bridge.addComponent(ent.id, type: "camera"); store.refreshSceneState() } }
        } label: {
            Label("Add Component", systemImage: "plus")
                .font(.caption.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(ZRETheme.accentRed.opacity(0.22))
                .foregroundColor(ZRETheme.accentRed)
                .cornerRadius(8)
        }
    }
}
