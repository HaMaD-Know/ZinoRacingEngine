import SwiftUI

struct EditorWorkspaceView: View {
    @ObservedObject var store: EditorStore

    var body: some View {
        VStack(spacing: 0) {
            TopToolbarView(store: store)

            GeometryReader { geo in
                let isCompact = geo.size.width < 820

                VStack(spacing: 0) {
                    HStack(spacing: 0) {
                        if store.showHierarchy && !store.fullScreenViewport && !isCompact {
                            HierarchyPanelView(store: store)
                                .frame(width: 245)
                        }

                        ZStack {
                            ZREMetalViewportView(store: store)
                                .ignoresSafeArea(edges: [])

                            if store.isPlaying {
                                PlayModeHUDView(store: store)
                            } else {
                                viewportOverlayBadges
                            }

                            if let toast = store.statusToast {
                                VStack {
                                    Text(toast)
                                        .font(.caption.weight(.semibold))
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 8)
                                        .background(Color.black.opacity(0.80))
                                        .foregroundColor(.white)
                                        .cornerRadius(10)
                                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(ZRETheme.border, lineWidth: 1))
                                        .padding(.top, 12)
                                    Spacer()
                                }
                                .transition(.opacity)
                            }
                        }

                        if store.showInspector && !store.fullScreenViewport && !isCompact {
                            InspectorPanelView(store: store)
                                .frame(width: 295)
                        }
                    }

                    if store.showBottomDrawer && !store.fullScreenViewport {
                        BottomDrawerView(store: store)
                            .frame(height: isCompact ? 200 : 215)
                    }
                }
            }
        }
        .background(ZRETheme.bgDark)
        .sheet(isPresented: $store.showImportPicker) {
            DocumentPickerView(
                onPickURL: { url in
                    store.showImportPicker = false
                    store.handleImportedFileURL(url)
                },
                onCancel: {
                    store.showImportPicker = false
                }
            )
        }
        .alert("Recover Unsaved Work?", isPresented: Binding(
            get: { store.pendingRecoveryPath != nil },
            set: { if !$0 { store.pendingRecoveryPath = nil } }
        )) {
            Button("Recover Autosave") { store.applyRecovery() }
            Button("Discard", role: .destructive) { store.discardRecovery() }
        } message: {
            Text("ZRE found an autosave recovery checkpoint from an interrupted session. Would you like to restore those unsaved changes?")
        }
    }

    private var viewportOverlayBadges: some View {
        VStack {
            HStack {
                HStack(spacing: 8) {
                    Text(store.cameraPreset.rawValue)
                    Text("•")
                    Text(store.gizmoMode.rawValue)
                    Text("•")
                    Text(String(format: "%.0f FPS", store.profiler.fps))
                }
                .font(.caption2.weight(.semibold).monospacedDigit())
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Color.black.opacity(0.55))
                .foregroundColor(ZRETheme.textPrimary)
                .cornerRadius(7)

                Spacer()
            }
            .padding(10)
            Spacer()
        }
        .allowsHitTesting(false)
    }
}
