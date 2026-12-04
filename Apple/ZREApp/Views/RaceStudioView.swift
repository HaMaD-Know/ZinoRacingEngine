import SwiftUI

struct RaceStudioView: View {
    @ObservedObject var store: EditorStore

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Label("RACE, AUDIO & INPUT", systemImage: "flag.checkered")
                    .font(.caption.weight(.bold))
                    .tracking(0.9)
                    .foregroundColor(ZRETheme.accentGreen)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(ZRETheme.panelHeader)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if let cfg = store.raceConfig {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("RACE RULES & AI DRIVERS")
                                .font(.caption2.weight(.bold))
                                .foregroundColor(ZRETheme.accentCyan)

                            Picker("Mode", selection: Binding(
                                get: { cfg.mode },
                                set: { m in
                                    var u = cfg; u.mode = m
                                    store.commitRaceConfig(u)
                                }
                            )) {
                                ForEach(["Circuit Race", "Time Trial", "Drift Challenge", "Drag Race"], id: \.self) {
                                    Text($0).tag($0)
                                }
                            }
                            .pickerStyle(.menu)

                            Stepper("Laps: \(cfg.totalLaps)", value: Binding(
                                get: { cfg.totalLaps },
                                set: { v in
                                    var u = cfg; u.totalLaps = v
                                    store.commitRaceConfig(u)
                                }
                            ), in: 1...10)
                            .font(.caption)

                            Stepper("AI Opponents: \(cfg.aiCount)", value: Binding(
                                get: { cfg.aiCount },
                                set: { v in
                                    var u = cfg; u.aiCount = v
                                    store.commitRaceConfig(u)
                                }
                            ), in: 0...3)
                            .font(.caption)

                            HStack {
                                Text("AI Difficulty: \(Int(cfg.aiDifficulty * 100))%").font(.caption2)
                                Slider(value: Binding(
                                    get: { cfg.aiDifficulty },
                                    set: { v in
                                        var u = cfg; u.aiDifficulty = v
                                        store.commitRaceConfig(u)
                                    }
                                ), in: 0.4...1.0)
                                .tint(ZRETheme.accentRed)
                            }

                            HStack {
                                Text("Countdown: \(Int(cfg.countdownSec))s").font(.caption2)
                                Slider(value: Binding(
                                    get: { cfg.countdownSec },
                                    set: { v in
                                        var u = cfg; u.countdownSec = v.rounded()
                                        store.commitRaceConfig(u)
                                    }
                                ), in: 0...5, step: 1)
                                .tint(ZRETheme.accentAmber)
                            }
                        }
                        .padding(10)
                        .background(ZRETheme.surfaceElevated.opacity(0.6))
                        .cornerRadius(10)
                    }

                    // Camera & Audio Mixer
                    VStack(alignment: .leading, spacing: 8) {
                        Text("CAMERA & PROCEDURAL AUDIO")
                            .font(.caption2.weight(.bold))
                            .foregroundColor(ZRETheme.accentCyan)

                        Picker("Play Camera", selection: $store.playCameraMode) {
                            ForEach(ZREPlayCameraMode.allCases) { m in
                                Text(m.rawValue).tag(m)
                            }
                        }
                        .pickerStyle(.menu)

                        Toggle("Mute Audio", isOn: Binding(
                            get: { store.audio.isMuted },
                            set: { store.audio.isMuted = $0 }
                        ))
                        .font(.caption)

                        HStack {
                            Text("Master Vol").font(.caption2)
                            Slider(value: Binding(
                                get: { store.audio.masterVolume },
                                set: { store.audio.masterVolume = $0 }
                            ), in: 0...1)
                            .tint(ZRETheme.accentGreen)
                        }

                        Button("Test Lap Chime") {
                            store.audio.playCue("lap_chime")
                        }
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(ZRETheme.accentAmber)
                    }
                    .padding(10)
                    .background(ZRETheme.surfaceElevated.opacity(0.6))
                    .cornerRadius(10)

                    // Input Status
                    VStack(alignment: .leading, spacing: 6) {
                        Text("INPUT DEVICES & ACCESSIBILITY")
                            .font(.caption2.weight(.bold))
                            .foregroundColor(ZRETheme.accentCyan)
                        Text("On-Screen Touch Driving Controls: Disabled in Play Test")
                            .font(.caption2.weight(.semibold))
                            .foregroundColor(ZRETheme.accentAmber)
                        Text("Hardware Keyboard: \(store.inputManager.hardwareKeyboardConnected ? "Detected" : "Ready (USB / Bluetooth)") — WASD / Arrows / Space (E-Brake) / R / C / P / Esc")
                            .font(.caption2)
                            .foregroundColor(ZRETheme.textSecondary)
                        Text("Gamepad: \(store.inputManager.connectedControllerName ?? "None connected (Bluetooth/MFi ready)")")
                            .font(.caption2)
                            .foregroundColor(store.inputManager.connectedControllerName != nil ? ZRETheme.accentGreen : ZRETheme.textSecondary)
                        Toggle("Reduce Motion (Calm Chase Camera)", isOn: $store.reduceMotion)
                            .font(.caption)
                            .padding(.top, 4)
                    }
                    .padding(10)
                    .background(ZRETheme.surfaceElevated.opacity(0.6))
                    .cornerRadius(10)
                }
                .padding(12)
            }
        }
        .background(ZRETheme.panelBg)
        .overlay(Rectangle().fill(ZRETheme.border).frame(width: 1), alignment: .leading)
    }
}
