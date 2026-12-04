import SwiftUI

struct WorldStudioView: View {
    @ObservedObject var store: EditorStore

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Label("WORLD & ENVIRONMENT", systemImage: "sun.horizon.fill")
                    .font(.caption.weight(.bold))
                    .tracking(0.9)
                    .foregroundColor(ZRETheme.accentAmber)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(ZRETheme.panelHeader)

            if let world = store.worldSettings {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        // Weather Presets
                        VStack(alignment: .leading, spacing: 8) {
                            Text("WEATHER & ATMOSPHERE")
                                .font(.caption2.weight(.bold))
                                .foregroundColor(ZRETheme.accentCyan)

                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 82), spacing: 6)], spacing: 6) {
                                ForEach(["Clear", "Sunset", "Overcast", "Rain", "Fog", "Night"], id: \.self) { w in
                                    Button(w) { store.applyWeather(w) }
                                        .font(.caption2.weight(.semibold))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 7)
                                        .background(world.environment.weather == w ? ZRETheme.accentRed : ZRETheme.bgDark)
                                        .foregroundColor(.white)
                                        .cornerRadius(7)
                                }
                            }

                            HStack {
                                Text("Time of Day: \(formatHour(world.environment.timeOfDay))")
                                    .font(.caption2.monospacedDigit())
                                Spacer()
                            }
                            Slider(value: Binding(
                                get: { world.environment.timeOfDay },
                                set: { v in
                                    var u = world; u.environment.timeOfDay = v
                                    store.commitWorldSettings(u)
                                }
                            ), in: 0...24)
                            .tint(ZRETheme.accentAmber)

                            HStack {
                                Text("Fog Density: \(Int(world.environment.fogDensity * 100))%").font(.caption2)
                                Slider(value: Binding(
                                    get: { world.environment.fogDensity },
                                    set: { v in
                                        var u = world; u.environment.fogDensity = v
                                        store.commitWorldSettings(u)
                                    }
                                ), in: 0...1)
                                .tint(ZRETheme.accentCyan)
                            }

                            HStack {
                                Text("Road Wetness: \(Int(world.environment.wetness * 100))%").font(.caption2)
                                Slider(value: Binding(
                                    get: { world.environment.wetness },
                                    set: { v in
                                        var u = world; u.environment.wetness = v
                                        store.commitWorldSettings(u)
                                    }
                                ), in: 0...1)
                                .tint(ZRETheme.accentCyan)
                            }
                        }
                        .padding(10)
                        .background(ZRETheme.surfaceElevated.opacity(0.6))
                        .cornerRadius(10)

                        // Procedural Terrain
                        VStack(alignment: .leading, spacing: 8) {
                            Text("PROCEDURAL TERRAIN")
                                .font(.caption2.weight(.bold))
                                .foregroundColor(ZRETheme.accentCyan)

                            Toggle("Enable Terrain", isOn: Binding(
                                get: { world.terrain.enabled },
                                set: { v in
                                    var u = world; u.terrain.enabled = v
                                    store.commitWorldSettings(u)
                                }
                            ))
                            .font(.caption)

                            Stepper("Noise Seed: \(world.terrain.seed)", value: Binding(
                                get: { world.terrain.seed },
                                set: { v in
                                    var u = world; u.terrain.seed = v
                                    store.commitWorldSettings(u)
                                }
                            ), in: 1...9999)
                            .font(.caption)

                            HStack {
                                Text("Peak Height: \(Int(world.terrain.maxHeight))m").font(.caption2)
                                Slider(value: Binding(
                                    get: { world.terrain.maxHeight },
                                    set: { v in
                                        var u = world; u.terrain.maxHeight = v
                                        store.commitWorldSettings(u)
                                    }
                                ), in: 0...45)
                                .tint(ZRETheme.accentGreen)
                            }

                            Button {
                                var u = world
                                u.terrain.seed = Int.random(in: 1...999)
                                store.commitWorldSettings(u)
                            } label: {
                                Label("Randomize Seed & Rebuild", systemImage: "dice")
                                    .font(.caption.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(ZRETheme.accentRed)
                                    .foregroundColor(.white)
                                    .cornerRadius(8)
                            }
                        }
                        .padding(10)
                        .background(ZRETheme.surfaceElevated.opacity(0.6))
                        .cornerRadius(10)
                    }
                    .padding(12)
                }
            }
        }
        .background(ZRETheme.panelBg)
        .overlay(Rectangle().fill(ZRETheme.border).frame(width: 1), alignment: .leading)
    }

    private func formatHour(_ h: Float) -> String {
        let totalMin = Int((h * 60).rounded()) % (24 * 60)
        return String(format: "%02d:%02d", totalMin / 60, totalMin % 60)
    }
}
