import Foundation
import simd

struct ZRETransformModel: Codable, Equatable {
    var position: [Float]
    var rotationDeg: [Float]
    var scale: [Float]
}

struct ZREMeshRendererModel: Codable, Equatable {
    var meshKey: String
    var assetGuid: String
}

struct ZREMaterialModel: Codable, Equatable {
    var baseColor: [Float]
    var metallic: Float
    var roughness: Float
    var clearcoat: Float
    var emissive: [Float]
    var doubleSided: Bool
}

struct ZRELightModel: Codable, Equatable {
    var type: String
    var color: [Float]
    var intensity: Float
    var range: Float
    var castShadows: Bool
}

struct ZRECameraModel: Codable, Equatable {
    var fovDeg: Float
    var nearClip: Float
    var farClip: Float
    var isPlayCamera: Bool
}

struct ZREColliderModel: Codable, Equatable {
    var shape: String
    var halfExtents: [Float]
    var isTrigger: Bool
}

struct ZREVehicleModel: Codable, Equatable {
    var preset: String
    var massKg: Float
    var maxEngineForce: Float
    var maxBrakeForce: Float
    var maxSteerDeg: Float
    var tireGrip: Float
    var dragCoeff: Float
    var wheelbase: Float
}

struct ZREEntityModel: Codable, Identifiable, Equatable {
    var id: UInt64
    var name: String
    var tag: String
    var parentId: UInt64
    var visible: Bool
    var locked: Bool
    var transform: ZRETransformModel
    var meshRenderer: ZREMeshRendererModel?
    var material: ZREMaterialModel?
    var light: ZRELightModel?
    var camera: ZRECameraModel?
    var collider: ZREColliderModel?
    var vehicle: ZREVehicleModel?
}

struct ZREProjectInfoModel: Codable {
    var loaded: Bool
    var schemaVersion: Int
    var engineVersion: String
    var projectGuid: String
    var name: String
    var templateName: String
    var graphicsPreset: String
    var activeScene: String
    var rootDir: String
}

struct ZREAssetModel: Codable, Identifiable, Equatable {
    var guid: String
    var name: String
    var type: String
    var originalFilename: String
    var relativeOriginalPath: String
    var relativeThumbnailPath: String
    var sourceProvider: String
    var sourceUrl: String
    var license: String
    var attribution: String
    var hash: String
    var fileSizeBytes: UInt64
    var vertexCount: UInt32
    var triangleCount: UInt32

    var id: String { guid }
}

struct ZREImportResultModel: Codable {
    var success: Bool
    var guid: String?
    var name: String?
    var relativeThumbnailPath: String?
    var vertexCount: UInt32?
    var triangleCount: UInt32?
    var warnings: String?
    var error: String?
}

struct ZRELogEntryModel: Codable, Identifiable, Equatable {
    var id: UInt64
    var timestamp: String
    var level: String
    var category: String
    var message: String
}

struct ZRERenderItemModel: Codable {
    var id: UInt64
    var meshKey: String
    var worldMatrix: [Float]
    var baseColor: [Float]
    var metallic: Float
    var roughness: Float
    var clearcoat: Float
    var emissive: [Float]
}

struct ZRERenderLightModel: Codable {
    var type: String
    var position: [Float]
    var direction: [Float]
    var color: [Float]
    var intensity: Float
}

struct ZRERenderListModel: Codable {
    var items: [ZRERenderItemModel]
    var lights: [ZRERenderLightModel]
}

struct ZREStandingEntry: Codable, Identifiable, Equatable {
    var name: String
    var isPlayer: Bool
    var rank: Int
    var lap: Int
    var speedKmh: Float
    var finished: Bool
    var finishTimeSec: Float

    var id: String { "\(rank)_\(name)" }
}

struct ZREVehicleTelemetryModel: Codable {
    var active: Bool
    var vehicleEntityId: UInt64
    var raceState: String
    var mode: String
    var countdownSec: Float
    var raceClockSec: Float
    var speedKmh: Float
    var rpm: Float
    var gear: Int
    var slipRatio: Float
    var currentLap: Int
    var totalLaps: Int
    var lastLapSec: Float
    var bestLapSec: Float
    var position: Int
    var totalRacers: Int
    var driftScore: Float
    var finished: Bool
    var chaseCamPos: [Float]
    var chaseCamTarget: [Float]
    var standings: [ZREStandingEntry]
    var audioCues: [String]
    var toasts: [String]
}

// MARK: - Studio Models

struct ZRETrackControlPointModel: Codable, Equatable, Identifiable {
    var position: [Float]
    var width: Float
    var bankingDeg: Float
    var surfaceType: String
    var id: String { "\(position)_\(width)_\(bankingDeg)" }
}

struct ZRETrackDefinitionModel: Codable, Equatable {
    var name: String
    var preset: String
    var closedLoop: Bool
    var barrierHeight: Float
    var checkpointsPerLap: Int
    var controlPoints: [ZRETrackControlPointModel]
}

struct ZRETrackValidationModel: Codable {
    var valid: Bool
    var lengthMeters: Float
    var checkpointCount: Int
    var warnings: [String]
    var errors: [String]
}

struct ZRETrackDebugCheckpoint: Codable {
    var index: Int
    var x: Float
    var y: Float
    var z: Float
    var width: Float
}

struct ZRETrackDebugModel: Codable {
    var racingLine: [[Float]]
    var closedLoop: Bool
    var checkpoints: [ZRETrackDebugCheckpoint]
}

struct ZREEnvironmentModel: Codable, Equatable {
    var timeOfDay: Float
    var weather: String
    var fogDensity: Float
    var wetness: Float
    var windStrength: Float
    var sunDirection: [Float]
    var sunColor: [Float]
    var sunIntensity: Float
    var skyZenith: [Float]
    var skyHorizon: [Float]
    var fogColor: [Float]
}

struct ZRETerrainModel: Codable, Equatable {
    var enabled: Bool
    var seed: Int
    var gridSize: Int
    var worldSize: Float
    var maxHeight: Float
    var trackClearance: Float
}

struct ZREWorldModel: Codable, Equatable {
    var environment: ZREEnvironmentModel
    var terrain: ZRETerrainModel
}

struct ZRERaceConfigModel: Codable, Equatable {
    var mode: String
    var totalLaps: Int
    var aiCount: Int
    var aiDifficulty: Float
    var countdownSec: Float
}

struct ZREUIWidgetModel: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var type: String
    var x: Float
    var y: Float
    var width: Float
    var height: Float
    var text: String
    var colorHex: String
    var bgColorHex: String
    var fontSize: Float
    var visible: Bool
    var dataBinding: String
    var actionBinding: String
}

struct ZREUIScreenModel: Codable, Equatable {
    var name: String
    var templateName: String
    var widgets: [ZREUIWidgetModel]
}

struct ZREBlockVariableModel: Codable, Identifiable, Equatable {
    var name: String
    var type: String
    var value: String
    var id: String { name }
}

struct ZREBlockNodeModel: Codable, Identifiable, Equatable {
    var id: String
    var kind: String
    var category: String
    var title: String
    var x: Float
    var y: Float
    var params: [String: String]
}

struct ZREBlockConnectionModel: Codable, Identifiable, Equatable {
    var id: String
    var fromNodeId: String
    var fromPort: String
    var toNodeId: String
}

struct ZREBlockGraphModel: Codable, Equatable {
    var schemaVersion: Int
    var name: String
    var variables: [ZREBlockVariableModel]
    var nodes: [ZREBlockNodeModel]
    var connections: [ZREBlockConnectionModel]
}

struct ZREBlockValidationModel: Codable {
    var valid: Bool
    var errors: [String]
    var warnings: [String]
}

struct ZREBlockTraceEntryModel: Codable, Identifiable {
    var event: String
    var nodeId: String
    var detail: String
    var id: String { "\(event)_\(nodeId)_\(detail)" }
}

struct ZREBlockTraceResponseModel: Codable {
    var variables: [String: String]
    var trace: [ZREBlockTraceEntryModel]
}

struct ZREExportReportModel: Codable {
    var success: Bool
    var outputDir: String
    var webExportDir: String?
    var manifestChecksum: String
    var fileCount: Int
    var exportedFiles: [String]
    var warnings: [String]
    var error: String
}

// MARK: - v0.3.0 Models (Validation, Replay, Animation, Particles)

struct ZREValidationReportModel: Codable {
    var passed: Bool
    var entityCount: Int
    var assetCount: Int
    var brokenParentCount: Int
    var missingAssetFileCount: Int
    var errors: [String]
    var warnings: [String]
}

struct ZREReplayInfoModel: Codable {
    var available: Bool
    var replaying: Bool
    var frameCount: Int
    var minTimeSec: Float
    var maxTimeSec: Float
    var currentTimeSec: Float
    var speed: Float
}

struct ZREAnimationKeyframeModel: Codable, Equatable, Identifiable {
    var timeSec: Float
    var position: [Float]
    var rotationDeg: [Float]
    var scale: [Float]
    var easing: String
    var id: Float { timeSec }
}

struct ZREAnimationTrackModel: Codable, Equatable, Identifiable {
    var targetEntityId: UInt64
    var targetName: String
    var keyframes: [ZREAnimationKeyframeModel]
    var id: UInt64 { targetEntityId }
}

struct ZREAnimationClipModel: Codable, Equatable {
    var name: String
    var durationSec: Float
    var loop: Bool
    var tracks: [ZREAnimationTrackModel]
}

struct ZREParticleConfigModel: Codable, Equatable {
    var preset: String
    var enabled: Bool
    var emitRate: Float
    var lifetimeSec: Float
    var startSize: Float
    var endSize: Float
    var gravity: Float
    var spread: Float
    var startColor: [Float]
    var endColor: [Float]
}

final class ZREEngineBridge {
    private let ctx: OpaquePointer
    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()

    init() {
        guard let c = zre_create() else {
            fatalError("Failed to initialize ZRE C++20 Engine Core")
        }
        self.ctx = c
    }

    deinit {
        zre_destroy(ctx)
    }

    private func takeString(_ ptr: UnsafePointer<CChar>?) -> String {
        guard let ptr else { return "" }
        let s = String(cString: ptr)
        zre_free_string(ptr)
        return s
    }

    var lastError: String {
        takeString(zre_last_error(ctx))
    }

    // MARK: - Project

    func createProject(dir: String, name: String, templateName: String) -> Bool {
        zre_project_create(ctx, dir, name, templateName)
    }

    func openProject(dir: String) -> Bool {
        zre_project_open(ctx, dir)
    }

    func saveProject() -> Bool {
        zre_project_save(ctx)
    }

    func autosaveRecovery() -> Bool {
        zre_project_autosave(ctx)
    }

    func hasRecovery(dir: String) -> Bool {
        zre_project_has_recovery(ctx, dir)
    }

    func recoverProject() -> Bool {
        zre_project_recover(ctx)
    }

    func discardRecovery() {
        zre_project_discard_recovery(ctx)
    }

    var isDirty: Bool {
        zre_project_is_dirty(ctx)
    }

    func setGraphicsPreset(_ preset: String) {
        zre_project_set_graphics_preset(ctx, preset)
    }

    func projectInfo() -> ZREProjectInfoModel? {
        let json = takeString(zre_project_get_info_json(ctx))
        guard let data = json.data(using: .utf8) else { return nil }
        return try? decoder.decode(ZREProjectInfoModel.self, from: data)
    }

    func exportRuntimeBundle() -> ZREExportReportModel? {
        let json = takeString(zre_project_export_bundle_json(ctx))
        guard let data = json.data(using: .utf8) else { return nil }
        return try? decoder.decode(ZREExportReportModel.self, from: data)
    }

    // MARK: - Scene & Entities

    func sceneTree() -> [ZREEntityModel] {
        let json = takeString(zre_scene_get_tree_json(ctx))
        guard let data = json.data(using: .utf8) else { return [] }
        return (try? decoder.decode([ZREEntityModel].self, from: data)) ?? []
    }

    func createPrimitive(kind: String, name: String = "", parentId: UInt64 = 0) -> UInt64 {
        zre_entity_create_primitive(ctx, kind, name, parentId)
    }

    func createFromAsset(guid: String, name: String = "", parentId: UInt64 = 0) -> UInt64 {
        zre_entity_create_from_asset(ctx, guid, name, parentId)
    }

    func deleteEntity(_ id: UInt64) -> Bool {
        zre_entity_delete(ctx, id)
    }

    func duplicateEntity(_ id: UInt64) -> UInt64 {
        zre_entity_duplicate(ctx, id)
    }

    func renameEntity(_ id: UInt64, newName: String) -> Bool {
        zre_entity_rename(ctx, id, newName)
    }

    func setEntityFlags(_ id: UInt64, visible: Bool, locked: Bool) -> Bool {
        zre_entity_set_flags(ctx, id, visible, locked)
    }

    func reparentEntity(_ id: UInt64, newParentId: UInt64) -> Bool {
        zre_entity_reparent(ctx, id, newParentId)
    }

    func setTransform(_ id: UInt64, position: SIMD3<Float>, rotationDeg: SIMD3<Float>, scale: SIMD3<Float>, recordUndo: Bool) -> Bool {
        zre_entity_set_transform(ctx, id, position.x, position.y, position.z, rotationDeg.x, rotationDeg.y, rotationDeg.z, scale.x, scale.y, scale.z, recordUndo)
    }

    func setMaterial(_ id: UInt64, baseColor: SIMD4<Float>, metallic: Float, roughness: Float, clearcoat: Float) -> Bool {
        zre_entity_set_material(ctx, id, baseColor.x, baseColor.y, baseColor.z, baseColor.w, metallic, roughness, clearcoat)
    }

    func addComponent(_ id: UInt64, type: String) -> Bool {
        zre_entity_add_component(ctx, id, type)
    }

    func removeComponent(_ id: UInt64, type: String) -> Bool {
        zre_entity_remove_component(ctx, id, type)
    }

    func setVehicle(_ id: UInt64, v: ZREVehicleModel) -> Bool {
        zre_entity_set_vehicle(ctx, id, v.preset, v.massKg, v.maxEngineForce, v.maxBrakeForce, v.maxSteerDeg, v.tireGrip, v.dragCoeff, v.wheelbase)
    }

    func setLight(_ id: UInt64, l: ZRELightModel) -> Bool {
        let r = l.color.count > 0 ? l.color[0] : 1
        let g = l.color.count > 1 ? l.color[1] : 1
        let b = l.color.count > 2 ? l.color[2] : 1
        return zre_entity_set_light(ctx, id, l.type, r, g, b, l.intensity, l.range, l.castShadows)
    }

    func setCamera(_ id: UInt64, c: ZRECameraModel) -> Bool {
        zre_entity_set_camera(ctx, id, c.fovDeg, c.nearClip, c.farClip, c.isPlayCamera)
    }

    func setCollider(_ id: UInt64, c: ZREColliderModel) -> Bool {
        let hx = c.halfExtents.count > 0 ? c.halfExtents[0] : 0.5
        let hy = c.halfExtents.count > 1 ? c.halfExtents[1] : 0.5
        let hz = c.halfExtents.count > 2 ? c.halfExtents[2] : 0.5
        return zre_entity_set_collider(ctx, id, c.shape, hx, hy, hz, c.isTrigger)
    }

    func pickRay(origin: SIMD3<Float>, dir: SIMD3<Float>) -> UInt64 {
        zre_scene_pick_ray(ctx, origin.x, origin.y, origin.z, dir.x, dir.y, dir.z)
    }

    func worldMatrix(for id: UInt64) -> simd_float4x4? {
        var arr = [Float](repeating: 0, count: 16)
        let ok = arr.withUnsafeMutableBufferPointer { buf in
            zre_entity_get_world_matrix(ctx, id, buf.baseAddress)
        }
        guard ok else { return nil }
        return simd_float4x4(columns: (
            SIMD4<Float>(arr[0], arr[1], arr[2], arr[3]),
            SIMD4<Float>(arr[4], arr[5], arr[6], arr[7]),
            SIMD4<Float>(arr[8], arr[9], arr[10], arr[11]),
            SIMD4<Float>(arr[12], arr[13], arr[14], arr[15])
        ))
    }

    // MARK: - Undo / Redo

    var canUndo: Bool { zre_can_undo(ctx) }
    var canRedo: Bool { zre_can_redo(ctx) }
    var undoLabel: String { takeString(zre_undo_label(ctx)) }
    var redoLabel: String { takeString(zre_redo_label(ctx)) }

    func undo() -> Bool { zre_undo(ctx) }
    func redo() -> Bool { zre_redo(ctx) }

    // MARK: - Rendering & Meshes

    func meshView(for meshKey: String) -> ZREMeshView? {
        var view = ZREMeshView()
        if zre_mesh_get_render_data(ctx, meshKey, &view) {
            return view
        }
        return nil
    }

    func embeddedTextureData(for meshKey: String) -> Data? {
        var ptr: UnsafePointer<UInt8>?
        var size: UInt32 = 0
        guard zre_mesh_get_embedded_texture(ctx, meshKey, &ptr, &size),
              let ptr, size > 0 else {
            return nil
        }
        return Data(bytes: ptr, count: Int(size))
    }

    func renderList() -> ZRERenderListModel {
        let json = takeString(zre_render_list_get_json(ctx))
        guard let data = json.data(using: .utf8),
              let model = try? decoder.decode(ZRERenderListModel.self, from: data) else {
            return ZRERenderListModel(items: [], lights: [])
        }
        return model
    }

    // MARK: - Assets

    func importAsset(path: String, provider: String = "My Files", sourceUrl: String = "", license: String = "User Owned", attribution: String = "") -> ZREImportResultModel {
        let json = takeString(zre_asset_import_file(ctx, path, provider, sourceUrl, license, attribution))
        guard let data = json.data(using: .utf8),
              let res = try? decoder.decode(ZREImportResultModel.self, from: data) else {
            return ZREImportResultModel(success: false, error: "Failed to decode import result")
        }
        return res
    }

    func assets() -> [ZREAssetModel] {
        let json = takeString(zre_asset_list_json(ctx))
        guard let data = json.data(using: .utf8) else { return [] }
        return (try? decoder.decode([ZREAssetModel].self, from: data)) ?? []
    }

    // MARK: - Track Studio

    func trackDefinition() -> ZRETrackDefinitionModel? {
        let json = takeString(zre_track_get_json(ctx))
        guard let data = json.data(using: .utf8) else { return nil }
        return try? decoder.decode(ZRETrackDefinitionModel.self, from: data)
    }

    func setTrackDefinition(_ def: ZRETrackDefinitionModel) -> Bool {
        guard let data = try? encoder.encode(def),
              let str = String(data: data, encoding: .utf8) else { return false }
        return zre_track_set_json(ctx, str)
    }

    func loadTrackPreset(_ preset: String) -> Bool {
        zre_track_load_preset(ctx, preset)
    }

    func validateTrack() -> ZRETrackValidationModel? {
        let json = takeString(zre_track_validate_json(ctx))
        guard let data = json.data(using: .utf8) else { return nil }
        return try? decoder.decode(ZRETrackValidationModel.self, from: data)
    }

    func trackDebug() -> ZRETrackDebugModel? {
        let json = takeString(zre_track_get_debug_json(ctx))
        guard let data = json.data(using: .utf8) else { return nil }
        return try? decoder.decode(ZRETrackDebugModel.self, from: data)
    }

    // MARK: - World Studio

    func worldSettings() -> ZREWorldModel? {
        let json = takeString(zre_world_get_json(ctx))
        guard let data = json.data(using: .utf8) else { return nil }
        return try? decoder.decode(ZREWorldModel.self, from: data)
    }

    func setWorldSettings(_ model: ZREWorldModel) -> Bool {
        guard let data = try? encoder.encode(model),
              let str = String(data: data, encoding: .utf8) else { return false }
        return zre_world_set_json(ctx, str)
    }

    func applyWeather(_ preset: String) -> Bool {
        zre_world_apply_weather(ctx, preset)
    }

    func regenerateTerrain() -> Bool {
        zre_world_regenerate_terrain(ctx)
    }

    // MARK: - Race & Play Mode

    func raceConfig() -> ZRERaceConfigModel? {
        let json = takeString(zre_race_get_config_json(ctx))
        guard let data = json.data(using: .utf8) else { return nil }
        return try? decoder.decode(ZRERaceConfigModel.self, from: data)
    }

    func setRaceConfig(_ cfg: ZRERaceConfigModel) -> Bool {
        guard let data = try? encoder.encode(cfg),
              let str = String(data: data, encoding: .utf8) else { return false }
        return zre_race_set_config_json(ctx, str)
    }

    func startPlay() -> Bool { zre_play_start(ctx) }
    func stopPlay() -> Bool { zre_play_stop(ctx) }
    var isPlaying: Bool { zre_play_is_playing(ctx) }
    func setPaused(_ paused: Bool) { zre_play_set_paused(ctx, paused) }
    var isPaused: Bool { zre_play_is_paused(ctx) }
    func stepPlay(deltaSec: Float) { zre_play_step(ctx, deltaSec) }
    func setPlayInput(throttle: Float, brake: Float, steer: Float, handbrake: Bool) {
        zre_play_set_input(ctx, throttle, brake, steer, handbrake)
    }
    func resetVehicle() { zre_play_reset_vehicle(ctx) }
    func playTelemetry() -> ZREVehicleTelemetryModel? {
        let json = takeString(zre_play_get_telemetry_json(ctx))
        guard let data = json.data(using: .utf8) else { return nil }
        return try? decoder.decode(ZREVehicleTelemetryModel.self, from: data)
    }

    // MARK: - UI Maker

    func uiScreen() -> ZREUIScreenModel? {
        let json = takeString(zre_ui_get_json(ctx))
        guard let data = json.data(using: .utf8) else { return nil }
        return try? decoder.decode(ZREUIScreenModel.self, from: data)
    }

    func setUIScreen(_ screen: ZREUIScreenModel) -> Bool {
        guard let data = try? encoder.encode(screen),
              let str = String(data: data, encoding: .utf8) else { return false }
        return zre_ui_set_json(ctx, str)
    }

    func loadUITemplate(_ templateName: String) -> Bool {
        zre_ui_load_template(ctx, templateName)
    }

    // MARK: - ZRE Blocks

    func blockGraph() -> ZREBlockGraphModel? {
        let json = takeString(zre_blocks_get_json(ctx))
        guard let data = json.data(using: .utf8) else { return nil }
        return try? decoder.decode(ZREBlockGraphModel.self, from: data)
    }

    func setBlockGraph(_ graph: ZREBlockGraphModel) -> Bool {
        guard let data = try? encoder.encode(graph),
              let str = String(data: data, encoding: .utf8) else { return false }
        return zre_blocks_set_json(ctx, str)
    }

    func loadBlockRecipe(_ recipeName: String) -> Bool {
        zre_blocks_load_recipe(ctx, recipeName)
    }

    func validateBlocks() -> ZREBlockValidationModel? {
        let json = takeString(zre_blocks_validate_json(ctx))
        guard let data = json.data(using: .utf8) else { return nil }
        return try? decoder.decode(ZREBlockValidationModel.self, from: data)
    }

    func blockPseudocode() -> String {
        takeString(zre_blocks_pseudocode(ctx))
    }

    func executeBlockEvent(_ eventKind: String, speedKmh: Float = 140) -> String {
        takeString(zre_blocks_execute_event(ctx, eventKind, speedKmh))
    }

    func blockTrace() -> ZREBlockTraceResponseModel? {
        let json = takeString(zre_blocks_get_trace_json(ctx))
        guard let data = json.data(using: .utf8) else { return nil }
        return try? decoder.decode(ZREBlockTraceResponseModel.self, from: data)
    }

    // MARK: - Logs

    func log(level: Int32 = 1, category: String, message: String) {
        zre_log_add(ctx, level, category, message)
    }

    func logs() -> [ZRELogEntryModel] {
        let json = takeString(zre_log_get_json(ctx))
        guard let data = json.data(using: .utf8) else { return [] }
        return (try? decoder.decode([ZRELogEntryModel].self, from: data)) ?? []
    }

    func clearLogs() {
        zre_log_clear(ctx)
    }

    // MARK: - v0.3.0 QA Validator & Prefabs

    func validateProject() -> ZREValidationReportModel? {
        let json = takeString(zre_project_validate_json(ctx))
        guard let data = json.data(using: .utf8) else { return nil }
        return try? decoder.decode(ZREValidationReportModel.self, from: data)
    }

    func repairReferences() -> Int {
        Int(zre_project_repair_references(ctx))
    }

    func savePrefab(entityId: UInt64, name: String) -> Bool {
        zre_prefab_save(ctx, entityId, name)
    }

    func listPrefabs() -> [String] {
        let json = takeString(zre_prefab_list_json(ctx))
        guard let data = json.data(using: .utf8) else { return [] }
        return (try? decoder.decode([String].self, from: data)) ?? []
    }

    func instantiatePrefab(name: String) -> UInt64 {
        zre_prefab_instantiate(ctx, name)
    }

    // MARK: - v0.3.0 Replay Mode

    func startReplay() -> Bool { zre_replay_start(ctx) }
    func stopReplay() { zre_replay_stop(ctx) }
    func setReplaySpeed(_ speed: Float) { zre_replay_set_speed(ctx, speed) }
    func scrubReplay(timeSec: Float) { zre_replay_scrub(ctx, timeSec) }

    func replayInfo() -> ZREReplayInfoModel? {
        let json = takeString(zre_replay_get_info_json(ctx))
        guard let data = json.data(using: .utf8) else { return nil }
        return try? decoder.decode(ZREReplayInfoModel.self, from: data)
    }

    // MARK: - v0.3.0 Animation & Particles

    func animationClip() -> ZREAnimationClipModel? {
        let json = takeString(zre_anim_get_json(ctx))
        guard let data = json.data(using: .utf8) else { return nil }
        return try? decoder.decode(ZREAnimationClipModel.self, from: data)
    }

    func setAnimationClip(_ clip: ZREAnimationClipModel) -> Bool {
        guard let data = try? encoder.encode(clip),
              let str = String(data: data, encoding: .utf8) else { return false }
        return zre_anim_set_json(ctx, str)
    }

    func scrubAnimation(timeSec: Float) {
        zre_anim_scrub(ctx, timeSec)
    }

    func addAnimationKeyframe(entityId: UInt64, timeSec: Float, easing: String) -> Bool {
        zre_anim_add_keyframe(ctx, entityId, timeSec, easing)
    }

    func particleConfig() -> ZREParticleConfigModel? {
        let json = takeString(zre_particles_get_config_json(ctx))
        guard let data = json.data(using: .utf8) else { return nil }
        return try? decoder.decode(ZREParticleConfigModel.self, from: data)
    }

    func setParticleConfig(_ cfg: ZREParticleConfigModel) -> Bool {
        guard let data = try? encoder.encode(cfg),
              let str = String(data: data, encoding: .utf8) else { return false }
        return zre_particles_set_config_json(ctx, str)
    }

    func loadParticlePreset(_ presetName: String) -> Bool {
        zre_particles_load_preset(ctx, presetName)
    }

    func burstParticles(x: Float, y: Float, z: Float, count: Int32 = 24) {
        zre_particles_burst_preview(ctx, x, y, z, count)
    }

    func stepParticles(deltaSec: Float) {
        zre_particles_step(ctx, deltaSec)
    }

    func particleInstances() -> [ZREParticleInstance] {
        var ptr: UnsafePointer<ZREParticleInstance>?
        var count: UInt32 = 0
        guard zre_particles_get_render_data(ctx, &ptr, &count),
              let base = ptr, count > 0 else {
            return []
        }
        return Array(UnsafeBufferPointer(start: base, count: Int(count)))
    }
}
