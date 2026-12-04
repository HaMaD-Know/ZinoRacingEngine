import SwiftUI

struct TrackStudioView: View {
    @ObservedObject var store: EditorStore
    @State private var selectedPointIdx: Int = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Label("TRACK STUDIO", systemImage: "road.lanes")
                    .font(.caption.weight(.bold))
                    .tracking(0.9)
                    .foregroundColor(ZRETheme.accentRed)
                Spacer()
                Toggle("Debug Line", isOn: $store.showTrackDebug)
                    .labelsHidden()
                    .scaleEffect(0.75)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(ZRETheme.panelHeader)

            if let track = store.trackDef {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        // Presets
                        VStack(alignment: .leading, spacing: 6) {
                            Text("TRACK PRESETS")
                                .font(.caption2.weight(.bold))
                                .foregroundColor(ZRETheme.textSecondary)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 6) {
                                    ForEach(["Grand Prix Circuit", "Oval Speedway", "Drift Touge", "Drag Strip", "Kart Circuit"], id: \.self) { p in
                                        Button(p) {
                                            selectedPointIdx = 0
                                            store.loadTrackPreset(p)
                                        }
                                        .font(.caption2.weight(.semibold))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(track.preset == p ? ZRETheme.accentRed : ZRETheme.surfaceElevated)
                                        .foregroundColor(.white)
                                        .cornerRadius(7)
                                    }
                                }
                            }
                        }
                        .padding(10)
                        .background(ZRETheme.surfaceElevated.opacity(0.6))
                        .cornerRadius(10)

                        // Global Track Settings
                        VStack(alignment: .leading, spacing: 8) {
                            Text("SPLINE & BARRIERS")
                                .font(.caption2.weight(.bold))
                                .foregroundColor(ZRETheme.accentCyan)

                            Toggle("Closed Loop Circuit", isOn: Binding(
                                get: { track.closedLoop },
                                set: { v in
                                    var updated = track; updated.closedLoop = v
                                    store.commitTrackDefinition(updated)
                                }
                            ))
                            .font(.caption)

                            HStack {
                                Text("Barrier Height: \(String(format: "%.2fm", track.barrierHeight))").font(.caption2)
                                Slider(value: Binding(
                                    get: { track.barrierHeight },
                                    set: { v in
                                        var updated = track; updated.barrierHeight = v
                                        store.commitTrackDefinition(updated)
                                    }
                                ), in: 0...2.5)
                                .tint(ZRETheme.accentRed)
                            }

                            Stepper("Checkpoints / Lap: \(track.checkpointsPerLap)", value: Binding(
                                get: { track.checkpointsPerLap },
                                set: { v in
                                    var updated = track; updated.checkpointsPerLap = max(2, min(20, v))
                                    store.commitTrackDefinition(updated)
                                }
                            ), in: 2...20)
                            .font(.caption)
                        }
                        .padding(10)
                        .background(ZRETheme.surfaceElevated.opacity(0.6))
                        .cornerRadius(10)

                        // Control Points Editor
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("CONTROL POINTS (\(track.controlPoints.count))")
                                    .font(.caption2.weight(.bold))
                                    .foregroundColor(ZRETheme.accentCyan)
                                Spacer()
                                Button {
                                    var updated = track
                                    let last = updated.controlPoints.last ?? ZRETrackControlPointModel(position: [0, 0, 0], width: 14, bankingDeg: 0, surfaceType: "Asphalt")
                                    let nextPt = ZRETrackControlPointModel(
                                        position: [last.position[0] + 18, last.position[1], last.position[2] + 12],
                                        width: last.width, bankingDeg: 0, surfaceType: last.surfaceType
                                    )
                                    updated.controlPoints.append(nextPt)
                                    selectedPointIdx = updated.controlPoints.count - 1
                                    store.commitTrackDefinition(updated)
                                } label: {
                                    Label("Add", systemImage: "plus").font(.caption2.weight(.semibold))
                                }
                            }

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 4) {
                                    ForEach(Array(track.controlPoints.enumerated()), id: \.offset) { idx, _ in
                                        Button("P\(idx + 1)") { selectedPointIdx = idx }
                                            .font(.caption2.weight(.bold))
                                            .padding(.horizontal, 9)
                                            .padding(.vertical, 5)
                                            .background(selectedPointIdx == idx ? ZRETheme.accentCyan : ZRETheme.bgDark)
                                            .foregroundColor(selectedPointIdx == idx ? .black : ZRETheme.textPrimary)
                                            .cornerRadius(6)
                                    }
                                }
                            }

                            if selectedPointIdx < track.controlPoints.count {
                                let cp = track.controlPoints[selectedPointIdx]
                                pointEditor(track: track, index: selectedPointIdx, cp: cp)
                            }
                        }
                        .padding(10)
                        .background(ZRETheme.surfaceElevated.opacity(0.6))
                        .cornerRadius(10)

                        // Validation Diagnostics
                        if let val = store.trackValidation {
                            VStack(alignment: .leading, spacing: 5) {
                                HStack {
                                    Image(systemName: val.valid ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                                        .foregroundColor(val.valid ? ZRETheme.accentGreen : ZRETheme.accentRed)
                                    Text(val.valid ? "Track Valid" : "Validation Errors")
                                        .font(.caption.weight(.bold))
                                        .foregroundColor(val.valid ? ZRETheme.accentGreen : ZRETheme.accentRed)
                                }
                                Text("Length: \(Int(val.lengthMeters.rounded())) m  •  Checkpoints: \(val.checkpointCount)")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundColor(ZRETheme.textSecondary)
                                ForEach(val.errors, id: \.self) { err in
                                    Text("• \(err)").font(.caption2).foregroundColor(ZRETheme.accentRed)
                                }
                                ForEach(val.warnings, id: \.self) { w in
                                    Text("• \(w)").font(.caption2).foregroundColor(ZRETheme.accentAmber)
                                }
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(ZRETheme.surfaceElevated.opacity(0.6))
                            .cornerRadius(10)
                        }
                    }
                    .padding(12)
                }
            }
        }
        .background(ZRETheme.panelBg)
        .overlay(Rectangle().fill(ZRETheme.border).frame(width: 1), alignment: .leading)
    }

    private func pointEditor(track: ZRETrackDefinitionModel, index: Int, cp: ZRETrackControlPointModel) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Width: \(Int(cp.width))m").font(.caption2)
                Slider(value: Binding(
                    get: { cp.width },
                    set: { v in
                        var u = track; u.controlPoints[index].width = v
                        store.commitTrackDefinition(u)
                    }
                ), in: 6...28)
                .tint(ZRETheme.accentRed)
            }
            HStack {
                Text("Banking: \(Int(cp.bankingDeg))°").font(.caption2)
                Slider(value: Binding(
                    get: { cp.bankingDeg },
                    set: { v in
                        var u = track; u.controlPoints[index].bankingDeg = v
                        store.commitTrackDefinition(u)
                    }
                ), in: -25...25)
                .tint(ZRETheme.accentAmber)
            }
            HStack {
                Text("Elevation Y: \(String(format: "%.1fm", cp.position[1]))").font(.caption2)
                Slider(value: Binding(
                    get: { cp.position[1] },
                    set: { v in
                        var u = track; u.controlPoints[index].position[1] = v
                        store.commitTrackDefinition(u)
                    }
                ), in: -5...20)
                .tint(ZRETheme.accentCyan)
            }
            Picker("Surface", selection: Binding(
                get: { cp.surfaceType },
                set: { s in
                    var u = track; u.controlPoints[index].surfaceType = s
                    store.commitTrackDefinition(u)
                }
            )) {
                ForEach(["Asphalt", "WetAsphalt", "Dirt", "Gravel"], id: \.self) { Text($0).tag($0) }
            }
            .pickerStyle(.segmented)

            if track.controlPoints.count > 4 {
                Button("Remove Point P\(index + 1)", role: .destructive) {
                    var u = track
                    u.controlPoints.remove(at: index)
                    selectedPointIdx = max(0, index - 1)
                    store.commitTrackDefinition(u)
                }
                .font(.caption2)
            }
        }
    }
}
