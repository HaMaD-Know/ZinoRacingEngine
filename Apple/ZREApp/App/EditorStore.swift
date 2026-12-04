import Foundation
import SwiftUI
import simd

@MainActor
final class EditorStore: ObservableObject {
    let bridge = ZREEngineBridge()
    weak var renderer: ZREMetalRenderer?

    @Published var currentProject: ZREProjectInfoModel?
    @Published var recentProjects: [ZREProjectSummary] = []

    @Published var entities: [ZREEntityModel] = []
    @Published var selectedEntityId: UInt64?
    @Published var assets: [ZREAssetModel] = []
    @Published var logs: [ZRELogEntryModel] = []

    @Published var isDirty: Bool = false
    @Published var canUndo: Bool = false
    @Published var canRedo: Bool = false
    @Published var undoLabel: String = ""
    @Published var redoLabel: String = ""

    @Published var gizmoMode: ZREGizmoMode = .translate
    @Published var snapEnabled: Bool = false
    @Published var showGrid: Bool = true {
        didSet { renderer?.showGrid = showGrid }
    }
    @Published var cameraPreset: ZRECameraPreset = .perspective {
        didSet { renderer?.applyPreset(cameraPreset) }
    }
    @Published var graphicsPreset: String = "Cinematic"

    // Layout toggles
    @Published var showHierarchy: Bool = true
    @Published var showInspector: Bool = true
    @Published var showBottomDrawer: Bool = true
    @Published var fullScreenViewport: Bool = false
    @Published var activeDrawerTab: Int = 0 // 0=Assets, 1=Console, 2=Profiler, 3=Build

    // Play mode & driving
    @Published var isPlaying: Bool = false
    @Published var isPaused: Bool = false
    @Published var telemetry: ZREVehicleTelemetryModel?
    @Published var throttleInput: Float = 0
    @Published var brakeInput: Float = 0
    @Published var steerInput: Float = 0
    @Published var handbrakeInput: Bool = false

    // Profiler
    @Published var profiler = ZREProfilerStats()

    // Modals / Status
    @Published var statusToast: String?
    @Published var showImportPicker: Bool = false
    @Published var pendingRecoveryPath: String?

    private var autosaveTimer: Timer?

    init() {
        refreshRecentProjects()
    }

    var selectedEntity: ZREEntityModel? {
        guard let id = selectedEntityId else { return nil }
        return entities.first(where: { $0.id == id })
    }

    func refreshRecentProjects() {
        recentProjects = ProjectManager.listProjects()
    }

    func createAndOpenProject(name: String, templateName: String) {
        let dir = ProjectManager.uniqueProjectURL(for: name).path
        if bridge.createProject(dir: dir, name: name, templateName: templateName) {
            onProjectOpened()
            showToast("Created '\(name)'")
        } else {
            showToast("Create failed: \(bridge.lastError)")
        }
    }

    func openProject(at path: String, checkRecovery: Bool = true) {
        if checkRecovery && bridge.hasRecovery(dir: path) {
            if bridge.openProject(dir: path) {
                onProjectOpened()
                pendingRecoveryPath = path
            } else {
                showToast("Open failed: \(bridge.lastError)")
            }
            return
        }
        if bridge.openProject(dir: path) {
            onProjectOpened()
        } else {
            showToast("Open failed: \(bridge.lastError)")
        }
    }

    func applyRecovery() {
        if bridge.recoverProject() {
            refreshAll()
            showToast("Recovered unsaved changes")
        }
        pendingRecoveryPath = nil
    }

    func discardRecovery() {
        bridge.discardRecovery()
        pendingRecoveryPath = nil
    }

    private func onProjectOpened() {
        currentProject = bridge.projectInfo()
        graphicsPreset = currentProject?.graphicsPreset ?? "Cinematic"
        selectedEntityId = nil
        renderer?.invalidateMeshCache()
        refreshAll()
        refreshRecentProjects()
        startAutosaveTimer()
    }

    func closeProjectToHome() {
        if isPlaying { stopPlay() }
        if isDirty { _ = bridge.saveProject() }
        autosaveTimer?.invalidate()
        autosaveTimer = nil
        currentProject = nil
        selectedEntityId = nil
        refreshRecentProjects()
    }

    func saveProject() {
        if bridge.saveProject() {
            refreshAll()
            refreshRecentProjects()
            showToast("Project saved")
        } else {
            showToast("Save failed: \(bridge.lastError)")
        }
    }

    func autosaveIfNeeded() {
        guard currentProject != nil, isDirty, !isPlaying else { return }
        _ = bridge.autosaveRecovery()
        refreshLogs()
    }

    private func startAutosaveTimer() {
        autosaveTimer?.invalidate()
        autosaveTimer = Timer.scheduledTimer(withTimeInterval: 45.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.autosaveIfNeeded()
            }
        }
    }

    func refreshAll() {
        refreshSceneState()
        assets = bridge.assets()
        refreshLogs()
        currentProject = bridge.projectInfo()
    }

    func refreshSceneState(updateSelection: Bool = true) {
        entities = bridge.sceneTree()
        if updateSelection, let sel = selectedEntityId, !entities.contains(where: { $0.id == sel }) {
            selectedEntityId = nil
        }
        isDirty = bridge.isDirty
        canUndo = bridge.canUndo
        canRedo = bridge.canRedo
        undoLabel = bridge.undoLabel
        redoLabel = bridge.redoLabel
    }

    func refreshLogs() {
        logs = bridge.logs()
    }

    func selectEntity(_ id: UInt64?) {
        selectedEntityId = id
    }

    func focusSelected() {
        guard let id = selectedEntityId,
              let wm = bridge.worldMatrix(for: id) else { return }
        renderer?.focusOn(position: SIMD3<Float>(wm.columns.3.x, wm.columns.3.y, wm.columns.3.z))
    }

    func addPrimitive(_ kind: String) {
        let newId = bridge.createPrimitive(kind: kind)
        if newId != 0 {
            selectedEntityId = newId
            refreshAll()
        }
    }

    func placeAssetInScene(_ asset: ZREAssetModel) {
        let newId = bridge.createFromAsset(guid: asset.guid, name: asset.name)
        if newId != 0 {
            selectedEntityId = newId
            refreshAll()
            focusSelected()
            showToast("Placed '\(asset.name)' in scene")
        }
    }

    func undo() {
        if bridge.undo() {
            refreshAll()
        }
    }

    func redo() {
        if bridge.redo() {
            refreshAll()
        }
    }

    func setGraphicsPreset(_ preset: String) {
        graphicsPreset = preset
        bridge.setGraphicsPreset(preset)
        refreshAll()
    }

    // MARK: - Asset Import

    func handleImportedFileURL(_ url: URL) {
        guard let projDir = currentProject?.rootDir else { return }
        let res = AssetImportService.importSecurityScopedFile(url: url, bridge: bridge, projectDir: projDir)
        if res.success {
            renderer?.invalidateMeshCache()
            refreshAll()
            if let name = res.name, let tris = res.triangleCount {
                showToast("Imported '\(name)' (\(tris) tris)")
            }
        } else {
            refreshLogs()
            showToast("Import failed: \(res.error ?? "Invalid asset")")
        }
    }

    // MARK: - Play Mode

    func startPlay() {
        guard !isPlaying else { return }
        if bridge.startPlay() {
            isPlaying = true
            isPaused = false
            throttleInput = 0
            brakeInput = 0
            steerInput = 0
            handbrakeInput = false
            telemetry = bridge.playTelemetry()
            refreshLogs()
        }
    }

    func stopPlay() {
        guard isPlaying else { return }
        _ = bridge.stopPlay()
        isPlaying = false
        isPaused = false
        telemetry = nil
        refreshAll()
    }

    func togglePausePlay() {
        guard isPlaying else { return }
        isPaused.toggle()
        bridge.setPaused(isPaused)
    }

    func resetPlayVehicle() {
        bridge.resetVehicle()
        telemetry = bridge.playTelemetry()
    }

    func stepPlaySimulation(deltaSec: Float) {
        bridge.setPlayInput(throttle: throttleInput, brake: brakeInput, steer: steerInput, handbrake: handbrakeInput)
        bridge.stepPlay(deltaSec: deltaSec)
        let tel = bridge.playTelemetry()
        let updatedEntities = bridge.sceneTree()
        DispatchQueue.main.async { [weak self] in
            self?.telemetry = tel
            self?.entities = updatedEntities
        }
    }

    func updateProfilerStats(_ stats: ZREProfilerStats) {
        profiler = stats
    }

    func showToast(_ msg: String) {
        statusToast = msg
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { [weak self] in
            if self?.statusToast == msg {
                self?.statusToast = nil
            }
        }
    }
}
