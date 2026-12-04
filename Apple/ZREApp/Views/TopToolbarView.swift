import SwiftUI

struct TopToolbarView: View {
    @ObservedObject var store: EditorStore

    var body: some View {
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
                .help("Back to Project Manager")

                HStack(spacing: 6) {
                    Text(store.currentProject?.name ?? "ZRE")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(ZRETheme.textPrimary)
                    if store.isDirty {
                        Circle()
                            .fill(ZRETheme.accentAmber)
                            .frame(width: 7, height: 7)
                            .help("Unsaved changes")
                    }
                }
                .padding(.trailing, 4)

                Button {
                    store.saveProject()
                } label: {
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
                    .help(store.canUndo ? "Undo \(store.undoLabel)" : "Nothing to Undo")

                    Button { store.redo() } label: {
                        Image(systemName: "arrow.uturn.forward")
                            .frame(width: 34, height: 34)
                            .background(ZRETheme.surfaceElevated)
                            .cornerRadius(8)
                    }
                    .disabled(!store.canRedo || store.isPlaying)
                    .help(store.canRedo ? "Redo \(store.redoLabel)" : "Nothing to Redo")
                }

                Divider().frame(height: 22)

                // Gizmos & Snapping
                Picker("Gizmo", selection: $store.gizmoMode) {
                    ForEach(ZREGizmoMode.allCases) { m in
                        Text(m.rawValue).tag(m)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 195)
                .disabled(store.isPlaying)

                Button {
                    store.snapEnabled.toggle()
                } label: {
                    Label("Snap", systemImage: "magnet")
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 7)
                        .background(store.snapEnabled ? ZRETheme.accentAmber.opacity(0.24) : ZRETheme.surfaceElevated)
                        .foregroundColor(store.snapEnabled ? ZRETheme.accentAmber : ZRETheme.textSecondary)
                        .cornerRadius(8)
                }

                Button {
                    store.showGrid.toggle()
                } label: {
                    Image(systemName: "grid")
                        .frame(width: 34, height: 34)
                        .background(store.showGrid ? ZRETheme.accentCyan.opacity(0.20) : ZRETheme.surfaceElevated)
                        .foregroundColor(store.showGrid ? ZRETheme.accentCyan : ZRETheme.textSecondary)
                        .cornerRadius(8)
                }

                Menu {
                    ForEach(ZRECameraPreset.allCases) { p in
                        Button {
                            store.cameraPreset = p
                        } label: {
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
                        Button {
                            store.startPlay()
                        } label: {
                            Label("Play", systemImage: "play.fill")
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background(ZRETheme.accentGreen)
                                .foregroundColor(.black)
                                .cornerRadius(8)
                        }
                    } else {
                        Button {
                            store.togglePausePlay()
                        } label: {
                            Label(store.isPaused ? "Resume" : "Pause", systemImage: store.isPaused ? "play.fill" : "pause.fill")
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(ZRETheme.accentAmber)
                                .foregroundColor(.black)
                                .cornerRadius(8)
                        }
                        Button {
                            store.stopPlay()
                        } label: {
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

                // Graphics Quality Preset
                Menu {
                    ForEach(["Cinematic", "High", "Balanced", "Performance"], id: \.self) { preset in
                        Button {
                            store.setGraphicsPreset(preset)
                        } label: {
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

                // Panel Visibility Toggles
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
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .background(ZRETheme.panelHeader)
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
