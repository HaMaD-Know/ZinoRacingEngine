import Foundation
import SwiftUI
import simd

enum ZREStudioTab: String, CaseIterable, Identifiable {
    case scene = "Scene"
    case track = "Track"
    case world = "World"
    case race = "Race"
    case vfxAnim = "VFX & Anim"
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
        case .vfxAnim: return "sparkles"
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
    let buildWorker = BuildWorkerService()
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
    @Published var prefabs: [String] = []
    @Published var validationReport: ZREValidationReportModel?
    @Published var replayInfo: ZREReplayInfoModel?
    @Published var animationClip: ZREAnimationClipModel?
    @Published var particleConfig: ZREParticleConfigModel?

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
    @Published var isPhotoMode: Bool = false
    @Published var isReplaying: Bool = false
    @Published var reduceMotion: Bool = false
    @Published var showHelpGuide: Bool = false
    @Published var telemetry: ZREVehicleTelemetryModel?
    @Published var throttleInput: Float = 0
    @Published var brakeInput: Float = 0
    @Published var steerInput: Float = 0
    @Published var handbrakeInput: Bool = false
    @Published var keyThrottle: Float = 0
    @Published var keyBrake: Float = 0
    @Published var keySteer: Float = 0
    @Published var keyHandbrake: Bool = false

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
        prefabs = bridge.listPrefabs()
        animationClip = bridge.animationClip()
        particleConfig = bridge.particleConfig()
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

    // MARK: - Play Mode & v0.3.0 Actions

    func startPlay() {
        guard !isPlaying else { return }
        activeStudio = .scene
        if bridge.startPlay() {
            isPlaying = true
            isPaused = false
            isPhotoMode = false
            isReplaying = false
            throttleInput = 0; brakeInput = 0; steerInput = 0; handbrakeInput = false
            keyThrottle = 0; keyBrake = 0; keySteer = 0; keyHandbrake = false
            audio.start()
            telemetry = bridge.playTelemetry()
            replayInfo = bridge.replayInfo()
            refreshAll()
        }
    }

    func stopPlay() {
        guard isPlaying else { return }
        if isReplaying {
            bridge.stopReplay()
        }
        _ = bridge.stopPlay()
        isPlaying = false
        isPaused = false
        isPhotoMode = false
        isReplaying = false
        telemetry = nil
        replayInfo = nil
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

    func resetCarToTrack() {
        resetPlayVehicle()
    }

    func cyclePlayCamera() {
        let all = ZREPlayCameraMode.allCases
        if let idx = all.firstIndex(of: playCameraMode) {
            playCameraMode = all[(idx + 1) % all.count]
        }
    }

    func togglePhotoMode() {
        guard isPlaying else { return }
        isPhotoMode.toggle()
        bridge.setPaused(isPhotoMode || isPaused)
        audio.setEnginePaused(isPhotoMode || isPaused)
        if isPhotoMode, let tel = telemetry,
           let playerEnt = entities.first(where: { $0.id == tel.vehicleEntityId }) {
            let p = playerEnt.transform.position
            renderer?.cameraTarget = SIMD3<Float>(p[0], p[1] + 0.8, p[2])
        }
    }

    func capturePhotoModeScreenshot() {
        guard let png = renderer?.captureScreenshotPNG(),
              let root = currentProject?.rootDir else {
            showToast("Screenshot capture unavailable")
            return
        }
        let dir = URL(fileURLWithPath: root).appendingPathComponent("Screenshots", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd_HHmmss"
        let url = dir.appendingPathComponent("ZRE_Photo_\(formatter.string(from: Date())).png")
        do {
            try png.write(to: url)
            showToast("Saved PNG to Screenshots/\(url.lastPathComponent)")
        } catch {
            showToast("Failed to save PNG: \(error.localizedDescription)")
        }
    }

    func startReplay() {
        guard isPlaying else { return }
        if bridge.startReplay() {
            isReplaying = true
            isPhotoMode = false
            isPaused = false
            replayInfo = bridge.replayInfo()
            audio.setEnginePaused(true)
            if let tel = telemetry,
               let playerEnt = entities.first(where: { $0.id == tel.vehicleEntityId }) {
                let p = playerEnt.transform.position
                renderer?.cameraTarget = SIMD3<Float>(p[0], p[1] + 0.8, p[2])
            }
        } else {
            showToast("Drive at least 0.2s before starting Replay")
        }
    }

    func stopReplay() {
        guard isReplaying else { return }
        bridge.stopReplay()
        isReplaying = false
        replayInfo = bridge.replayInfo()
        audio.setEnginePaused(isPaused)
    }

    func scrubReplay(timeSec: Float) {
        bridge.scrubReplay(timeSec: timeSec)
        replayInfo = bridge.replayInfo()
        entities = bridge.sceneTree()
    }

    func setReplaySpeed(_ speed: Float) {
        bridge.setReplaySpeed(speed)
        replayInfo = bridge.replayInfo()
    }

    func stepPlaySimulation(deltaSec: Float) {
        inputManager.pollController()

        if isPhotoMode {
            return
        }

        if isReplaying {
            let speed = max(replayInfo?.speed ?? 1.0, 0.1)
            let nextT = (replayInfo?.currentTimeSec ?? 0) + deltaSec * speed
            let minT = replayInfo?.minTimeSec ?? 0
            let maxT = replayInfo?.maxTimeSec ?? 0
            let wrapped = (maxT > minT && nextT > maxT) ? minT : nextT
            bridge.scrubReplay(timeSec: wrapped)
            let updatedInfo = bridge.replayInfo()
            let updatedEntities = bridge.sceneTree()
            Task { @MainActor [weak self] in
                self?.replayInfo = updatedInfo
                self?.entities = updatedEntities
            }
            return
        }

        // Hardware keyboard (ZREKeyboardMTKView + GCKeyboard) + Gamepad only — zero touch-screen driving controls
        let effThrottle = max(keyThrottle, max(inputManager.gcKeyThrottle, inputManager.gamepadThrottle))
        let effBrake = max(keyBrake, max(inputManager.gcKeyBrake, inputManager.gamepadBrake))
        let effSteer: Float
        if abs(keySteer) > 0.01 { effSteer = keySteer }
        else if abs(inputManager.gcKeySteer) > 0.01 { effSteer = inputManager.gcKeySteer }
        else { effSteer = inputManager.gamepadSteer }
        let effHandbrake = keyHandbrake || inputManager.gcKeyHandbrake || inputManager.gamepadHandbrake

        bridge.setPlayInput(throttle: effThrottle, brake: effBrake, steer: effSteer, handbrake: effHandbrake)
        bridge.stepPlay(deltaSec: deltaSec)
        let tel = bridge.playTelemetry()
        let rep = bridge.replayInfo()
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
            worldSettings = bridge.worldSettings()
        }

        Task { @MainActor [weak self] in
            self?.telemetry = tel
            self?.replayInfo = rep
            self?.entities = updatedEntities
        }
    }

    // MARK: - Prefabs, QA Validator & Diagnostic Bundle

    func loadPrefabs() {
        prefabs = bridge.listPrefabs()
    }

    func saveSelectedAsPrefab(name: String) {
        guard let selId = selectedEntityId else { return }
        if bridge.savePrefab(entityId: selId, name: name) {
            loadPrefabs()
            showToast("Saved prefab '\(name)'")
        } else {
            showToast("Failed to save prefab")
        }
    }

    func instantiatePrefab(name: String) {
        let newId = bridge.instantiatePrefab(name: name)
        if newId != 0 {
            selectedEntityId = newId
            refreshAll()
            focusSelected()
            showToast("Instantiated '\(name)'")
        }
    }

    func runProjectValidation() {
        validationReport = bridge.validateProject()
        refreshLogs()
    }

    func repairProjectReferences() {
        let fixed = bridge.repairReferences()
        refreshAll()
        runProjectValidation()
        showToast("Repaired \(fixed) broken reference(s)")
    }

    func exportDiagnosticBundle() {
        guard let root = currentProject?.rootDir else { return }
        let rep = bridge.validateProject()
        validationReport = rep
        let diagDir = URL(fileURLWithPath: root).appendingPathComponent("Builds/Diagnostics", isDirectory: true)
        try? FileManager.default.createDirectory(at: diagDir, withIntermediateDirectories: true)

        let payload: [String: Any] = [
            "engineVersion": "0.3.0",
            "project": currentProject?.name ?? "Untitled",
            "entityCount": entities.count,
            "assetCount": assets.count,
            "gpuName": profiler.gpuName,
            "fps": profiler.fps,
            "validationPassed": rep?.passed ?? false,
            "errors": rep?.errors ?? [],
            "warnings": rep?.warnings ?? [],
            "recentLogs": logs.suffix(40).map { "[\($0.level)] \($0.category): \($0.message)" }
        ]
        if let data = try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted]) {
            let outURL = diagDir.appendingPathComponent("ZRE_Diagnostic_Report.json")
            try? data.write(to: outURL)
            showToast("Saved Builds/Diagnostics/ZRE_Diagnostic_Report.json")
        }
    }

    // MARK: - VFX & Animation Studio

    func loadAnimationAndParticles() {
        animationClip = bridge.animationClip()
        particleConfig = bridge.particleConfig()
    }

    func addKeyframeForSelected(timeSec: Float, easing: String) {
        guard let selId = selectedEntityId else {
            showToast("Select an entity first")
            return
        }
        if bridge.addAnimationKeyframe(entityId: selId, timeSec: timeSec, easing: easing) {
            animationClip = bridge.animationClip()
            isDirty = bridge.isDirty
            showToast("Added keyframe @ \(String(format: "%.2fs", timeSec))")
        }
    }

    func scrubAnimation(timeSec: Float) {
        bridge.scrubAnimation(timeSec: timeSec)
        entities = bridge.sceneTree()
    }

    func loadParticlePreset(_ preset: String) {
        if bridge.loadParticlePreset(preset) {
            particleConfig = bridge.particleConfig()
            isDirty = bridge.isDirty
        }
    }

    func triggerParticleBurst() {
        let p = selectedEntity?.transform.position ?? [0, 1.2, 0]
        bridge.burstParticles(x: p[0], y: p[1] + 0.5, z: p[2], count: 32)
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
