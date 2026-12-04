import SwiftUI

@main
struct ZREApp: App {
    @StateObject private var store = EditorStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            Group {
                if store.currentProject != nil {
                    EditorWorkspaceView(store: store)
                } else {
                    HomeView(store: store)
                }
            }
            .preferredColorScheme(.dark)
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .background || newPhase == .inactive {
                    store.autosaveIfNeeded()
                }
            }
        }
    }
}
