import Foundation
import SwiftUI
import simd

enum ZREStudioTab: String, CaseIterable, Identifiable {
    case scene = "Scene"
    case track = "Track"
    case world = "World"
    case race = "Race"
    case uiMaker = "UI Maker"
    case blocks = "Blocks"
    case aiBridge = "AI Bridge"

    var id: String { rawValue }
    var icon: String {
        switch self {
        case .scene: return "cube.transparent.fill"
        case .track: return "road.lanes"
        case .world: return "sun.horizon.fill"
        case .race: return "flag.checkered"
        case .uiMaker: return "rectangle.3.group.fill"
        case .blocks: return "square.grid.3x3.topleft.filled"
        case .aiBridge: return "network"
        }
    }
}

@MainActor
final class EditorStore: ObservableObject {
    let bridge = ZREEngineBridge()
    let audio = ZREAudioEngine()
    let inputManager = ZREInputManager()
    let mcpServer = ZREMCPServer()
    weak var renderer: ZREMetalRenderer?

    @Published var activeStudio: ZREStudioTab = .scene
    @Published var currentProject: ZREProjectInfoModel?
    @Published var recentProjects: [ZREProjectSummary] = []

    @Published var entities: [ZREEntityModel] = []
    @Published var selectedEntityId: UInt64?
    @Published var assets: [ZREAssetModel] = []
    @Published var logs: [ZRELogEntryModel] = []

    // Studios state
    @Published var trackDef: ZRETrackDefinitionModel?
    @Published var trackValidation: ZRETrackValidationModel?
    @Published var trackDebug: ZRETrackDebugModel?
    @Published var worldSettings: ZREWorldModel?
    @Published var raceConfig: ZRERaceConfigModel?
    @Published var uiScreen: ZREUIScreenModel?
    @Published var blockGraph: ZREBlockGraphModel?
    @Published var blockValidation: ZREBlockValidationModel?
    @Published var blockTrace: ZREBlockTraceResponseModel?
    @Published var blockPseudocode: String = ""
    @Published var lastExportReport: ZREExportReportModel?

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
    @Published var showWireframe: Bool = false {
        didSet { renderer?.showWireframe = showWireframe }
    }
    @Published var showTrackDebug: Bool = true {
        didSet { renderer?.showTrackDebug = showTrackDebug }
    }
    @Published var cameraPreset: ZRECameraPreset = .perspective {
        didSet { renderer?.applyPreset(cameraPreset) }
    }
    @Published var playCameraMode: ZREPlayCameraMode = .chase
    @Published var graphicsPreset: String = "Cinematic"

    // Layout toggles
    @Published var showHierarchy: Bool = true
    @Published var showInspector: Bool = true
    @Published var showBottomDrawer: Bool = true
    @Published var fullScreenViewport: Bool = false
    @Published var activeDrawerTab: Int = 0

    // Play mode & driving
    @Published var isPlaying: Bool = false
    @Published var isPaused: Bool = false
    @Published var telemetry: ZREVehicleTelemetryModel?
    @Published var throttleInput: Float = 0
    @Published var brakeInput: Float = 0
    @Published var steerInput: Float = 0
    @Published var handbrakeInput: Bool = false
    @Published var keyThrottle: Float = 0
    @Published var keyBrake: Float = 0
    @Published var keySteer: Float = 0

    @Published var profiler = ZREProfilerStats()
    @Published var statusToast: String?
    @Published var showImportPicker: Bool = false
    @Published var pendingRecoveryPath: String?

    private var autosaveTimer: Timer?

    init() {
        mcpServer.store = self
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
        renderer?.updateShadowQualityForPreset(graphicsPreset)
        selectedEntityId = nil
        activeStudio = .scene
        lastExportReport = nil
        renderer?.invalidateMeshCache()
        refreshAll()
        refreshRecentProjects()
        startAutosaveTimer()
    }

    func closeProjectToHome() {
        if isPlaying { stopPlay() }
        if mcpServer.isRunning { mcpServer.stop() }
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
        refreshStudios()
        assets = bridge.assets()
        refreshLogs()
        currentProject = bridge.projectInfo()
    }

    func refreshStudios() {
        trackDef = bridge.trackDefinition()
        trackValidation = bridge.validateTrack()
        trackDebug = bridge.trackDebug()
        worldSettings = bridge.worldSettings()
        raceConfig = bridge.raceConfig()
        uiScreen = bridge.uiScreen()
        blockGraph = bridge.blockGraph()
        blockValidation = bridge.validateBlocks()
        blockPseudocode = bridge.blockPseudocode()
        blockTrace = bridge.blockTrace()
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
        if bridge.undo() { refreshAll() }
    }

    func redo() {
        if bridge.redo() { refreshAll() }
    }

    func setGraphicsPreset(_ preset: String) {
        graphicsPreset = preset
        bridge.setGraphicsPreset(preset)
        renderer?.updateShadowQualityForPreset(preset)
        refreshAll()
    }

    // MARK: - Studio Mutators

    func loadTrackPreset(_ preset: String) {
        if bridge.loadTrackPreset(preset) {
            renderer?.invalidateMesh(key: "track:active")
            renderer?.invalidateMesh(key: "world:terrain")
            refreshAll()
            showToast("Loaded track '\(preset)'")
        }
    }

    func commitTrackDefinition(_ def: ZRETrackDefinitionModel) {
        if bridge.setTrackDefinition(def) {
            renderer?.invalidateMesh(key: "track:active")
            renderer?.invalidateMesh(key: "world:terrain")
            refreshAll()
        }
    }

    func applyWeather(_ preset: String) {
        if bridge.applyWeather(preset) {
            refreshAll()
        }
    }

    func commitWorldSettings(_ world: ZREWorldModel) {
        if bridge.setWorldSettings(world) {
            renderer?.invalidateMesh(key: "world:terrain")
            refreshAll()
        }
    }

    func regenerateTerrain() {
        if bridge.regenerateTerrain() {
            renderer?.invalidateMesh(key: "world:terrain")
            refreshAll()
        }
    }

    func commitRaceConfig(_ cfg: ZRERaceConfigModel) {
        if bridge.setRaceConfig(cfg) {
            refreshAll()
        }
    }

    func loadUITemplate(_ tmpl: String) {
        if bridge.loadUITemplate(tmpl) {
            refreshStudios()
            refreshLogs()
        }
    }

    func commitUIScreen(_ screen: ZREUIScreenModel) {
        if bridge.setUIScreen(screen) {
            refreshStudios()
            isDirty = bridge.isDirty
        }
    }

    func loadBlockRecipe(_ recipe: String) {
        if bridge.loadBlockRecipe(recipe) {
            refreshStudios()
            refreshLogs()
        }
    }

    func commitBlockGraph(_ graph: ZREBlockGraphModel) {
        if bridge.setBlockGraph(graph) {
            refreshStudios()
            isDirty = bridge.isDirty
        }
    }

    func testBlockEvent(_ eventKind: String) {
        _ = bridge.executeBlockEvent(eventKind, speedKmh: 150)
        refreshStudios()
        showToast("Executed \(eventKind)")
    }

    func runRuntimeBundleExport() {
        lastExportReport = bridge.exportRuntimeBundle()
        refreshLogs()
        if let rep = lastExportReport, rep.success {
            showToast("Exported \(rep.fileCount) runtime files")
        }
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
        activeStudio = .scene
        if bridge.startPlay() {
            isPlaying = true
            isPaused = false
            throttleInput = 0; brakeInput = 0; steerInput = 0; handbrakeInput = false
            audio.start()
            telemetry = bridge.playTelemetry()
            refreshAll()
        }
    }

    func stopPlay() {
        guard isPlaying else { return }
        _ = bridge.stopPlay()
        isPlaying = false
        isPaused = false
        telemetry = nil
        audio.stopEngineSound()
        refreshAll()
    }

    func togglePausePlay() {
        guard isPlaying else { return }
        isPaused.toggle()
        bridge.setPaused(isPaused)
        audio.setEnginePaused(isPaused)
    }

    func resetPlayVehicle() {
        bridge.resetVehicle()
        telemetry = bridge.playTelemetry()
    }

    func cyclePlayCamera() {
        let all = ZREPlayCameraMode.allCases
        if let idx = all.firstIndex(of: playCameraMode) {
            playCameraMode = all[(idx + 1) % all.count]
        }
    }

    func stepPlaySimulation(deltaSec: Float) {
        inputManager.pollController()
        let effThrottle = max(throttleInput, max(keyThrottle, inputManager.gamepadThrottle))
        let effBrake = max(brakeInput, max(keyBrake, inputManager.gamepadBrake))
        let effSteer: Float
        if abs(steerInput) > 0.01 { effSteer = steerInput }
        else if abs(keySteer) > 0.01 { effSteer = keySteer }
        else { effSteer = inputManager.gamepadSteer }
        let effHandbrake = handbrakeInput || inputManager.gamepadHandbrake

        bridge.setPlayInput(throttle: effThrottle, brake: effBrake, steer: effSteer, handbrake: effHandbrake)
        bridge.stepPlay(deltaSec: deltaSec)
        let tel = bridge.playTelemetry()
        let updatedEntities = bridge.sceneTree()

        if let tel {
            if isPaused || tel.raceState == "Countdown" {
                audio.updateVehicle(rpm: 950 + effThrottle * 2200, throttle: effThrottle, slipRatio: 0)
            } else {
                audio.updateVehicle(rpm: tel.rpm, throttle: effThrottle, slipRatio: tel.slipRatio)
            }
            for cue in tel.audioCues {
                audio.playCue(cue)
            }
            if let firstToast = tel.toasts.first {
                showToast(firstToast)
            }
            // Refresh world lighting if a BlockVM rule changed weather/time
            worldSettings = bridge.worldSettings()
        }

        Task { @MainActor [weak self] in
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
