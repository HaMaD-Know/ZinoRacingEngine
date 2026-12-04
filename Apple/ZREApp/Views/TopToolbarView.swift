import SwiftUI

struct TopToolbarView: View {
    @ObservedObject var store: EditorStore

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    // Home + Project Title
                    Button {
                        store.closeProjectToHome()
                    } label: {
                        Image(systemName: "chevron.left.square.fill")
                            .font(.title3)
                            .foregroundColor(ZRETheme.textSecondary)
                            .frame(width: 34, height: 34)
                    }

                    HStack(spacing: 6) {
                        Text(store.currentProject?.name ?? "ZRE")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(ZRETheme.textPrimary)
                        if store.isDirty {
                            Circle()
                                .fill(ZRETheme.accentAmber)
                                .frame(width: 7, height: 7)
                        }
                    }

                    Button { store.saveProject() } label: {
                        Label("Save", systemImage: "square.and.arrow.down")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(store.isDirty ? ZRETheme.accentCyan.opacity(0.22) : ZRETheme.surfaceElevated)
                            .foregroundColor(store.isDirty ? ZRETheme.accentCyan : ZRETheme.textSecondary)
                            .cornerRadius(8)
                    }

                    Divider().frame(height: 22)

                    // Undo / Redo
                    HStack(spacing: 4) {
                        Button { store.undo() } label: {
                            Image(systemName: "arrow.uturn.backward")
                                .frame(width: 34, height: 34)
                                .background(ZRETheme.surfaceElevated)
                                .cornerRadius(8)
                        }
                        .disabled(!store.canUndo || store.isPlaying)

                        Button { store.redo() } label: {
                            Image(systemName: "arrow.uturn.forward")
                                .frame(width: 34, height: 34)
                                .background(ZRETheme.surfaceElevated)
                                .cornerRadius(8)
                        }
                        .disabled(!store.canRedo || store.isPlaying)
                    }

                    Divider().frame(height: 22)

                    // Gizmos & Viewport Options
                    Picker("Gizmo", selection: $store.gizmoMode) {
                        ForEach(ZREGizmoMode.allCases) { m in
                            Text(m.rawValue).tag(m)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 185)
                    .disabled(store.isPlaying)

                    Button { store.snapEnabled.toggle() } label: {
                        Image(systemName: "magnet")
                            .frame(width: 34, height: 34)
                            .background(store.snapEnabled ? ZRETheme.accentAmber.opacity(0.24) : ZRETheme.surfaceElevated)
                            .foregroundColor(store.snapEnabled ? ZRETheme.accentAmber : ZRETheme.textSecondary)
                            .cornerRadius(8)
                    }

                    Button { store.showGrid.toggle() } label: {
                        Image(systemName: "grid")
                            .frame(width: 34, height: 34)
                            .background(store.showGrid ? ZRETheme.accentCyan.opacity(0.20) : ZRETheme.surfaceElevated)
                            .foregroundColor(store.showGrid ? ZRETheme.accentCyan : ZRETheme.textSecondary)
                            .cornerRadius(8)
                    }

                    Button { store.showWireframe.toggle() } label: {
                        Image(systemName: "square.on.square.dashed")
                            .frame(width: 34, height: 34)
                            .background(store.showWireframe ? ZRETheme.accentAmber.opacity(0.24) : ZRETheme.surfaceElevated)
                            .foregroundColor(store.showWireframe ? ZRETheme.accentAmber : ZRETheme.textSecondary)
                            .cornerRadius(8)
                    }

                    Menu {
                        ForEach(ZRECameraPreset.allCases) { p in
                            Button { store.cameraPreset = p } label: {
                                HStack {
                                    Text(p.rawValue)
                                    if store.cameraPreset == p { Image(systemName: "checkmark") }
                                }
                            }
                        }
                        Divider()
                        Button("Focus Selected") { store.focusSelected() }
                            .disabled(store.selectedEntityId == nil)
                    } label: {
                        Label(store.cameraPreset.rawValue, systemImage: "camera.viewfinder")
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(ZRETheme.surfaceElevated)
                            .foregroundColor(ZRETheme.textPrimary)
                            .cornerRadius(8)
                    }

                    Divider().frame(height: 22)

                    // Play / Pause / Stop
                    HStack(spacing: 6) {
                        if !store.isPlaying {
                            Button { store.startPlay() } label: {
                                Label("Play", systemImage: "play.fill")
                                    .font(.caption.weight(.bold))
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 7)
                                    .background(ZRETheme.accentGreen)
                                    .foregroundColor(.black)
                                    .cornerRadius(8)
                            }
                        } else {
                            Button { store.togglePausePlay() } label: {
                                Label(store.isPaused ? "Resume" : "Pause", systemImage: store.isPaused ? "play.fill" : "pause.fill")
                                    .font(.caption.weight(.bold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(ZRETheme.accentAmber)
                                    .foregroundColor(.black)
                                    .cornerRadius(8)
                            }
                            Button { store.stopPlay() } label: {
                                Label("Stop", systemImage: "stop.fill")
                                    .font(.caption.weight(.bold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(ZRETheme.accentRed)
                                    .foregroundColor(.white)
                                    .cornerRadius(8)
                            }
                        }
                    }

                    Divider().frame(height: 22)

                    Menu {
                        ForEach(["Cinematic", "High", "Balanced", "Performance"], id: \.self) { preset in
                            Button { store.setGraphicsPreset(preset) } label: {
                                HStack {
                                    Text(preset)
                                    if store.graphicsPreset == preset { Image(systemName: "checkmark") }
                                }
                            }
                        }
                    } label: {
                        Label(store.graphicsPreset, systemImage: "sparkles")
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(ZRETheme.surfaceElevated)
                            .foregroundColor(ZRETheme.accentAmber)
                            .cornerRadius(8)
                    }

                    HStack(spacing: 4) {
                        panelToggleButton(icon: "sidebar.left", active: store.showHierarchy && !store.fullScreenViewport) {
                            store.fullScreenViewport = false
                            store.showHierarchy.toggle()
                        }
                        panelToggleButton(icon: "sidebar.right", active: store.showInspector && !store.fullScreenViewport) {
                            store.fullScreenViewport = false
                            store.showInspector.toggle()
                        }
                        panelToggleButton(icon: "rectangle.bottomthird.inset.filled", active: store.showBottomDrawer && !store.fullScreenViewport) {
                            store.fullScreenViewport = false
                            store.showBottomDrawer.toggle()
                        }
                        panelToggleButton(icon: store.fullScreenViewport ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right",
                                          active: store.fullScreenViewport) {
                            store.fullScreenViewport.toggle()
                        }
                        panelToggleButton(icon: "questionmark.circle", active: store.showHelpGuide) {
                            store.showHelpGuide = true
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
            }
            .background(ZRETheme.panelHeader)

            // Studio Switcher Strip
            if !store.isPlaying && !store.fullScreenViewport {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(ZREStudioTab.allCases) { tab in
                            let active = store.activeStudio == tab
                            Button {
                                store.activeStudio = tab
                            } label: {
                                Label(tab.rawValue, systemImage: tab.icon)
                                    .font(.caption2.weight(active ? .bold : .medium))
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 5)
                                    .background(active ? ZRETheme.accentRed : ZRETheme.surfaceElevated.opacity(0.65))
                                    .foregroundColor(active ? .white : ZRETheme.textSecondary)
                                    .cornerRadius(7)
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                }
                .background(ZRETheme.bgDark)
            }
        }
        .overlay(Rectangle().fill(ZRETheme.border).frame(height: 1), alignment: .bottom)
    }

    private func panelToggleButton(icon: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .frame(width: 34, height: 34)
                .background(active ? ZRETheme.accentCyan.opacity(0.20) : ZRETheme.surfaceElevated)
                .foregroundColor(active ? ZRETheme.accentCyan : ZRETheme.textSecondary)
                .cornerRadius(8)
        }
    }
}
