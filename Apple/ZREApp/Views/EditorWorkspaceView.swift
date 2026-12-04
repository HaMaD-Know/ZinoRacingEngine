import SwiftUI

struct EditorWorkspaceView: View {
    @ObservedObject var store: EditorStore
    @ObservedObject private var mcp: ZREMCPServer

    init(store: EditorStore) {
        self.store = store
        self._mcp = ObservedObject(wrappedValue: store.mcpServer)
    }

    var body: some View {
        VStack(spacing: 0) {
            TopToolbarView(store: store)

            GeometryReader { geo in
                let isCompact = geo.size.width < 820

                if !store.isPlaying && store.activeStudio == .uiMaker {
                    UIMakerView(store: store)
                } else if !store.isPlaying && store.activeStudio == .blocks {
                    BlocksStudioView(store: store)
                } else if !store.isPlaying && store.activeStudio == .aiBridge {
                    MCPBridgeView(store: store, mcp: store.mcpServer)
                } else {
                    VStack(spacing: 0) {
                        HStack(spacing: 0) {
                            if store.activeStudio == .scene && store.showHierarchy && !store.fullScreenViewport && !isCompact {
                                HierarchyPanelView(store: store)
                                    .frame(width: 240)
                            }

                            ZStack {
                                ZREMetalViewportView(store: store)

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
                                            .background(Color.black.opacity(0.82))
                                            .foregroundColor(.white)
                                            .cornerRadius(10)
                                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(ZRETheme.border, lineWidth: 1))
                                            .padding(.top, 12)
                                        Spacer()
                                    }
                                    .transition(.opacity)
                                }
                            }

                            if !store.isPlaying && !store.fullScreenViewport && !isCompact {
                                switch store.activeStudio {
                                case .scene:
                                    if store.showInspector {
                                        InspectorPanelView(store: store)
                                            .frame(width: 290)
                                    }
                                case .track:
                                    TrackStudioView(store: store)
                                        .frame(width: 310)
                                case .world:
                                    WorldStudioView(store: store)
                                        .frame(width: 300)
                                case .race:
                                    RaceStudioView(store: store)
                                        .frame(width: 300)
                                case .vfxAnim:
                                    AnimationVFXStudioView(store: store)
                                        .frame(width: 310)
                                default:
                                    EmptyView()
                                }
                            }
                        }

                        if store.showBottomDrawer && !store.fullScreenViewport && !store.isPlaying {
                            BottomDrawerView(store: store)
                                .frame(height: isCompact ? 195 : 210)
                        }
                    }
                }
            }
        }
        .background(ZRETheme.bgDark)
        .focusable()
        .onKeyPress(phases: [.down, .up]) { press in
            handleKeyPress(press)
        }
        .sheet(isPresented: $store.showHelpGuide) {
            QuickStartGuideView()
        }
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
        .alert("Confirm MCP Delete Request", isPresented: Binding(
            get: { mcp.pendingDestructiveEntityId != nil },
            set: { if !$0 { mcp.denyPendingDelete() } }
        )) {
            Button("Delete '\(mcp.pendingDestructiveName)'", role: .destructive) {
                mcp.confirmPendingDelete()
            }
            Button("Deny", role: .cancel) {
                mcp.denyPendingDelete()
            }
        } message: {
            Text("An external MCP client requested deletion of entity '\(mcp.pendingDestructiveName)'. Allow?")
        }
    }

    private func handleKeyPress(_ press: KeyPress) -> KeyPress.Result {
        let down = (press.phase == .down)
        if store.isPlaying {
            switch press.key {
            case .upArrow, KeyEquivalent("w"), KeyEquivalent("W"):
                store.keyThrottle = down ? 1.0 : 0.0
                return .handled
            case .downArrow, KeyEquivalent("s"), KeyEquivalent("S"):
                store.keyBrake = down ? 1.0 : 0.0
                return .handled
            case .leftArrow, KeyEquivalent("a"), KeyEquivalent("A"):
                store.keySteer = down ? -1.0 : 0.0
                return .handled
            case .rightArrow, KeyEquivalent("d"), KeyEquivalent("D"):
                store.keySteer = down ? 1.0 : 0.0
                return .handled
            case .space:
                store.keyHandbrake = down
                return .handled
            case KeyEquivalent("r"), KeyEquivalent("R"):
                if down { store.resetPlayVehicle() }
                return .handled
            case KeyEquivalent("c"), KeyEquivalent("C"):
                if down { store.cyclePlayCamera() }
                return .handled
            case KeyEquivalent("p"), KeyEquivalent("P"):
                if down { store.togglePhotoMode() }
                return .handled
            case .escape:
                if down {
                    if store.isPhotoMode { store.togglePhotoMode() }
                    else if store.isReplaying { store.stopReplay() }
                    else { store.togglePausePlay() }
                }
                return .handled
            default:
                return .ignored
            }
        }
        return .ignored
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
                    if let w = store.worldSettings?.environment.weather {
                        Text("•")
                        Text(w)
                    }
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
