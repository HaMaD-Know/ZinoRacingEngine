import Foundation
import Metal
import MetalKit
import UIKit
import simd

enum ZREGizmoMode: String, CaseIterable, Identifiable {
    case translate = "Move"
    case rotate = "Rotate"
    case scale = "Scale"
    var id: String { rawValue }
}

enum ZRECameraPreset: String, CaseIterable, Identifiable {
    case perspective = "Perspective"
    case top = "Top"
    case front = "Front"
    case right = "Right"
    var id: String { rawValue }
}

enum ZREPlayCameraMode: String, CaseIterable, Identifiable {
    case chase = "Chase"
    case closeChase = "Close Chase"
    case hood = "Hood"
    case bumper = "Bumper"
    case trackside = "Trackside"
    var id: String { rawValue }
}

enum ZREAxis: Int {
    case none = 0
    case x = 1
    case y = 2
    case z = 3
}

struct ZREProfilerStats {
    var fps: Double = 0
    var cpuFrameMs: Double = 0
    var drawCalls: Int = 0
    var triangles: Int = 0
    var gpuName: String = "Metal GPU"
    var sampleCount: Int = 1
}

private struct GPUMesh {
    let vertexBuffer: MTLBuffer
    let indexBuffer: MTLBuffer
    let indexCount: Int
    let albedoTexture: MTLTexture?
}

private struct GizmoVertex {
    var pos: SIMD3<Float>
    var color: SIMD4<Float>
}

@MainActor
final class ZREMetalRenderer: NSObject, MTKViewDelegate {
    let device: MTLDevice
    private let commandQueue: MTLCommandQueue
    private var shadowPipeline: MTLRenderPipelineState!
    private var skyPipeline: MTLRenderPipelineState!
    private var pbrPipeline: MTLRenderPipelineState!
    private var gridPipeline: MTLRenderPipelineState!
    private var particlePipeline: MTLRenderPipelineState!
    private var gizmoPipeline: MTLRenderPipelineState!
    private weak var boundMTKView: MTKView?
    private var depthWriteLessEqual: MTLDepthStencilState!
    private var depthNoWrite: MTLDepthStencilState!
    private var depthAlwaysNoWrite: MTLDepthStencilState!

    private var shadowMap: MTLTexture!
    private var currentShadowSize: Int = 2048
    private var fallbackWhiteTexture: MTLTexture!
    private var shadowSampler: MTLSamplerState!
    private var textureSampler: MTLSamplerState!
    private let textureLoader: MTKTextureLoader

    let effectiveSampleCount: Int
    private var meshCache: [String: GPUMesh] = [:]

    weak var store: EditorStore?

    // Camera state (right-handed Y-up)
    var cameraTarget = SIMD3<Float>(0, 1.0, -48.0)
    var cameraYaw: Float = 0.72
    var cameraPitch: Float = 0.36
    var cameraDistance: Float = 22.0
    var cameraPreset: ZRECameraPreset = .perspective
    var isOrthographic: Bool = false
    var showGrid: Bool = true
    var showWireframe: Bool = false
    var showTrackDebug: Bool = true
    var viewportSize = CGSize(width: 800, height: 600)

    // Gizmo drag state
    private var activeAxis: ZREAxis = .none
    private var dragStartEntityId: UInt64 = 0
    private var dragStartTransform: ZRETransformModel?
    private var dragLastPoint: CGPoint = .zero

    // Timing & telemetry
    private var lastFrameTime: CFTimeInterval = CACurrentMediaTime()
    private var lastTelemetryPublish: CFTimeInterval = 0
    private var smoothedCpuMs: Double = 16.6

    init?(mtkView: MTKView, store: EditorStore) {
        guard let dev = MTLCreateSystemDefaultDevice(),
              let queue = dev.makeCommandQueue() else {
            return nil
        }
        self.device = dev
        self.commandQueue = queue
        self.store = store
        self.boundMTKView = mtkView
        self.effectiveSampleCount = dev.supportsTextureSampleCount(4) ? 4 : 1
        self.textureLoader = MTKTextureLoader(device: dev)

        super.init()

        mtkView.device = dev
        mtkView.colorPixelFormat = .bgra8Unorm
        mtkView.depthStencilPixelFormat = .depth32Float
        mtkView.sampleCount = effectiveSampleCount
        mtkView.clearColor = MTLClearColor(red: 0.06, green: 0.07, blue: 0.09, alpha: 1.0)
        mtkView.preferredFramesPerSecond = 60

        createResources()
        buildPipelines(view: mtkView)
    }

    private func createResources() {
        createShadowTexture(size: 2048)

        let whiteDesc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: 1, height: 1, mipmapped: false)
        whiteDesc.usage = [.shaderRead]
        fallbackWhiteTexture = device.makeTexture(descriptor: whiteDesc)
        var whitePixel: [UInt8] = [255, 255, 255, 255]
        fallbackWhiteTexture.replace(region: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0, withBytes: &whitePixel, bytesPerRow: 4)

        let sDesc = MTLSamplerDescriptor()
        sDesc.minFilter = .nearest
        sDesc.magFilter = .nearest
        sDesc.sAddressMode = .clampToEdge
        sDesc.tAddressMode = .clampToEdge
        shadowSampler = device.makeSamplerState(descriptor: sDesc)

        let tDesc = MTLSamplerDescriptor()
        tDesc.minFilter = .linear
        tDesc.magFilter = .linear
        tDesc.mipFilter = .linear
        tDesc.sAddressMode = .repeat
        tDesc.tAddressMode = .repeat
        textureSampler = device.makeSamplerState(descriptor: tDesc)
    }

    private func createShadowTexture(size: Int) {
        currentShadowSize = size
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .depth32Float, width: size, height: size, mipmapped: false)
        desc.usage = [.renderTarget, .shaderRead]
        desc.storageMode = .private
        shadowMap = device.makeTexture(descriptor: desc)
    }

    func updateShadowQualityForPreset(_ preset: String) {
        let targetSize: Int
        switch preset {
        case "Cinematic": targetSize = 2048
        case "High", "Balanced": targetSize = 1024
        default: targetSize = 512
        }
        if targetSize != currentShadowSize {
            createShadowTexture(size: targetSize)
        }
    }

    private func buildPipelines(view: MTKView) {
        guard let library = device.makeDefaultLibrary() else {
            fatalError("Failed to load default Metal shader library")
        }

        let dsLess = MTLDepthStencilDescriptor()
        dsLess.depthCompareFunction = .lessEqual
        dsLess.isDepthWriteEnabled = true
        depthWriteLessEqual = device.makeDepthStencilState(descriptor: dsLess)

        let dsNoWrite = MTLDepthStencilDescriptor()
        dsNoWrite.depthCompareFunction = .lessEqual
        dsNoWrite.isDepthWriteEnabled = false
        depthNoWrite = device.makeDepthStencilState(descriptor: dsNoWrite)

        let dsAlways = MTLDepthStencilDescriptor()
        dsAlways.depthCompareFunction = .always
        dsAlways.isDepthWriteEnabled = false
        depthAlwaysNoWrite = device.makeDepthStencilState(descriptor: dsAlways)

        // Vertex Descriptor matching ZREVertex (48 bytes)
        let vDesc = MTLVertexDescriptor()
        vDesc.attributes[0].format = .float3; vDesc.attributes[0].offset = 0;  vDesc.attributes[0].bufferIndex = 0
        vDesc.attributes[1].format = .float3; vDesc.attributes[1].offset = 12; vDesc.attributes[1].bufferIndex = 0
        vDesc.attributes[2].format = .float2; vDesc.attributes[2].offset = 24; vDesc.attributes[2].bufferIndex = 0
        vDesc.attributes[3].format = .float4; vDesc.attributes[3].offset = 32; vDesc.attributes[3].bufferIndex = 0
        vDesc.layouts[0].stride = MemoryLayout<ZREVertex>.stride

        // Shadow Depth Pipeline (no color attachment)
        let shDesc = MTLRenderPipelineDescriptor()
        shDesc.vertexFunction = library.makeFunction(name: "shadowVertex")
        shDesc.vertexDescriptor = vDesc
        shDesc.depthAttachmentPixelFormat = .depth32Float
        shadowPipeline = try! device.makeRenderPipelineState(descriptor: shDesc)

        // Sky
        let skyDesc = MTLRenderPipelineDescriptor()
        skyDesc.vertexFunction = library.makeFunction(name: "skyVertex")
        skyDesc.fragmentFunction = library.makeFunction(name: "skyFragment")
        skyDesc.colorAttachments[0].pixelFormat = view.colorPixelFormat
        skyDesc.depthAttachmentPixelFormat = view.depthStencilPixelFormat
        skyDesc.rasterSampleCount = effectiveSampleCount
        skyPipeline = try! device.makeRenderPipelineState(descriptor: skyDesc)

        // PBR
        let pbrDesc = MTLRenderPipelineDescriptor()
        pbrDesc.vertexFunction = library.makeFunction(name: "pbrVertex")
        pbrDesc.fragmentFunction = library.makeFunction(name: "pbrFragment")
        pbrDesc.vertexDescriptor = vDesc
        pbrDesc.colorAttachments[0].pixelFormat = view.colorPixelFormat
        pbrDesc.depthAttachmentPixelFormat = view.depthStencilPixelFormat
        pbrDesc.rasterSampleCount = effectiveSampleCount
        pbrPipeline = try! device.makeRenderPipelineState(descriptor: pbrDesc)

        // Grid
        let gridDesc = MTLRenderPipelineDescriptor()
        gridDesc.vertexFunction = library.makeFunction(name: "gridVertex")
        gridDesc.fragmentFunction = library.makeFunction(name: "gridFragment")
        gridDesc.colorAttachments[0].pixelFormat = view.colorPixelFormat
        gridDesc.colorAttachments[0].isBlendingEnabled = true
        gridDesc.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        gridDesc.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        gridDesc.colorAttachments[0].sourceAlphaBlendFactor = .sourceAlpha
        gridDesc.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha
        gridDesc.depthAttachmentPixelFormat = view.depthStencilPixelFormat
        gridDesc.rasterSampleCount = effectiveSampleCount
        gridPipeline = try! device.makeRenderPipelineState(descriptor: gridDesc)

        // Gizmo & Debug Overlay
        let gDesc = MTLVertexDescriptor()
        gDesc.attributes[0].format = .float3; gDesc.attributes[0].offset = 0; gDesc.attributes[0].bufferIndex = 0
        gDesc.attributes[1].format = .float4; gDesc.attributes[1].offset = MemoryLayout<SIMD3<Float>>.stride; gDesc.attributes[1].bufferIndex = 0
        gDesc.layouts[0].stride = MemoryLayout<GizmoVertex>.stride

        let gizmoDesc = MTLRenderPipelineDescriptor()
        gizmoDesc.vertexFunction = library.makeFunction(name: "gizmoVertex")
        gizmoDesc.fragmentFunction = library.makeFunction(name: "gizmoFragment")
        gizmoDesc.vertexDescriptor = gDesc
        gizmoDesc.colorAttachments[0].pixelFormat = view.colorPixelFormat
        gizmoDesc.colorAttachments[0].isBlendingEnabled = true
        gizmoDesc.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        gizmoDesc.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        gizmoDesc.depthAttachmentPixelFormat = view.depthStencilPixelFormat
        gizmoDesc.rasterSampleCount = effectiveSampleCount
        gizmoPipeline = try! device.makeRenderPipelineState(descriptor: gizmoDesc)

        // Instanced Particle Billboards
        let partDesc = MTLRenderPipelineDescriptor()
        partDesc.vertexFunction = library.makeFunction(name: "particleVertex")
        partDesc.fragmentFunction = library.makeFunction(name: "particleFragment")
        partDesc.colorAttachments[0].pixelFormat = view.colorPixelFormat
        partDesc.colorAttachments[0].isBlendingEnabled = true
        partDesc.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        partDesc.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        partDesc.colorAttachments[0].sourceAlphaBlendFactor = .sourceAlpha
        partDesc.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha
        partDesc.depthAttachmentPixelFormat = view.depthStencilPixelFormat
        partDesc.rasterSampleCount = effectiveSampleCount
        particlePipeline = try! device.makeRenderPipelineState(descriptor: partDesc)
    }

    func captureScreenshotPNG() -> Data? {
        guard let view = boundMTKView, view.bounds.width > 1, view.bounds.height > 1 else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = view.contentScaleFactor
        let renderer = UIGraphicsImageRenderer(bounds: view.bounds, format: format)
        let image = renderer.image { _ in
            view.drawHierarchy(in: view.bounds, afterScreenUpdates: false)
        }
        return image.pngData()
    }

    func invalidateMeshCache() {
        meshCache.removeAll()
    }

    func invalidateMesh(key: String) {
        meshCache.removeValue(forKey: key)
    }

    private func getOrUploadMesh(key: String, bridge: ZREEngineBridge) -> GPUMesh? {
        if let cached = meshCache[key] { return cached }
        guard let view = bridge.meshView(for: key),
              view.vertexCount > 0, view.indexCount > 0,
              let verts = view.vertices, let inds = view.indices else {
            return nil
        }
        let vBytes = Int(view.vertexCount) * MemoryLayout<ZREVertex>.stride
        let iBytes = Int(view.indexCount) * MemoryLayout<UInt32>.stride
        guard let vb = device.makeBuffer(bytes: UnsafeRawPointer(verts), length: vBytes, options: .storageModeShared),
              let ib = device.makeBuffer(bytes: UnsafeRawPointer(inds), length: iBytes, options: .storageModeShared) else {
            return nil
        }
        var tex: MTLTexture?
        if let texData = bridge.embeddedTextureData(for: key) {
            tex = try? textureLoader.newTexture(data: texData, options: [.SRGB: false])
        }
        let gm = GPUMesh(vertexBuffer: vb, indexBuffer: ib, indexCount: Int(view.indexCount), albedoTexture: tex)
        meshCache[key] = gm
        return gm
    }

    // MARK: - Camera Math

    func applyPreset(_ preset: ZRECameraPreset) {
        cameraPreset = preset
        switch preset {
        case .perspective:
            isOrthographic = false
            cameraYaw = 0.72
            cameraPitch = 0.36
        case .top:
            isOrthographic = true
            cameraYaw = 0.0
            cameraPitch = 1.54
        case .front:
            isOrthographic = true
            cameraYaw = 0.0
            cameraPitch = 0.0
        case .right:
            isOrthographic = true
            cameraYaw = Float.pi * 0.5
            cameraPitch = 0.0
        }
    }

    func focusOn(position: SIMD3<Float>) {
        cameraTarget = position
        cameraDistance = max(min(cameraDistance, 16.0), 5.0)
    }

    private func currentCameraEyeAndTarget(store: EditorStore) -> (eye: SIMD3<Float>, target: SIMD3<Float>) {
        if store.isPlaying, !store.isPhotoMode, !store.isReplaying,
           let tel = store.telemetry, tel.active,
           let playerEnt = store.entities.first(where: { $0.id == tel.vehicleEntityId }) {
            let p = SIMD3<Float>(playerEnt.transform.position[0], playerEnt.transform.position[1], playerEnt.transform.position[2])
            let yaw = playerEnt.transform.rotationDeg[1] * .pi / 180.0
            let fwd = SIMD3<Float>(sin(yaw), 0, cos(yaw))
            if store.reduceMotion {
                return (p - fwd * 8.2 + SIMD3<Float>(0, 3.4, 0), p + fwd * 3.0 + SIMD3<Float>(0, 0.9, 0))
            }
            switch store.playCameraMode {
            case .chase:
                if tel.chaseCamPos.count == 3, tel.chaseCamTarget.count == 3 {
                    return (
                        SIMD3<Float>(tel.chaseCamPos[0], tel.chaseCamPos[1], tel.chaseCamPos[2]),
                        SIMD3<Float>(tel.chaseCamTarget[0], tel.chaseCamTarget[1], tel.chaseCamTarget[2])
                    )
                }
            case .closeChase:
                return (p - fwd * 4.4 + SIMD3<Float>(0, 1.85, 0), p + fwd * 3.0 + SIMD3<Float>(0, 0.9, 0))
            case .hood:
                return (p + fwd * 0.4 + SIMD3<Float>(0, 1.32, 0), p + fwd * 14.0 + SIMD3<Float>(0, 0.9, 0))
            case .bumper:
                return (p + fwd * 2.15 + SIMD3<Float>(0, 0.52, 0), p + fwd * 18.0 + SIMD3<Float>(0, 0.48, 0))
            case .trackside:
                return (SIMD3<Float>(0, 14.0, -72.0), p + SIMD3<Float>(0, 0.8, 0))
            }
        }
        let cp = cos(cameraPitch), sp = sin(cameraPitch)
        let cy = cos(cameraYaw), sy = sin(cameraYaw)
        let offset = SIMD3<Float>(cp * sy, sp, cp * cy) * cameraDistance
        return (cameraTarget + offset, cameraTarget)
    }

    private func computeViewProj(eye: SIMD3<Float>, target: SIMD3<Float>, aspect: Float) -> (view: simd_float4x4, proj: simd_float4x4, vp: simd_float4x4) {
        let up = abs(simd_normalize(eye - target).y) > 0.98 ? SIMD3<Float>(0, 0, -1) : SIMD3<Float>(0, 1, 0)
        let view = Self.lookAtRH(eye: eye, target: target, up: up)
        let proj: simd_float4x4
        if isOrthographic {
            let halfH = max(cameraDistance * 0.45, 1.0)
            let halfW = halfH * max(aspect, 0.1)
            proj = Self.orthoMetal(left: -halfW, right: halfW, bottom: -halfH, top: halfH, nearZ: 0.1, farZ: 500.0)
        } else {
            proj = Self.perspectiveMetal(fovYRad: 58.0 * .pi / 180.0, aspect: max(aspect, 0.1), nearZ: 0.1, farZ: 700.0)
        }
        return (view, proj, proj * view)
    }

    // MARK: - MTKViewDelegate

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        if size.width > 0 && size.height > 0 {
            viewportSize = view.bounds.size
        }
    }

    func draw(in view: MTKView) {
        let frameStart = CACurrentMediaTime()
        let dt = Float(min(max(frameStart - lastFrameTime, 0.0001), 0.1))
        lastFrameTime = frameStart

        guard let store else { return }
        if view.bounds.width > 0 && view.bounds.height > 0 {
            viewportSize = view.bounds.size
        }

        if store.isPlaying {
            store.stepPlaySimulation(deltaSec: dt)
        } else {
            store.bridge.stepParticles(deltaSec: dt)
        }

        guard let rpd = view.currentRenderPassDescriptor,
              let drawable = view.currentDrawable,
              let cmdBuf = commandQueue.makeCommandBuffer() else {
            return
        }

        let aspect = Float(view.drawableSize.width / max(view.drawableSize.height, 1.0))
        let (eye, target) = currentCameraEyeAndTarget(store: store)
        let (_, _, vp) = computeViewProj(eye: eye, target: target, aspect: aspect)
        let camFwd = simd_normalize(target - eye)
        let worldUp = abs(camFwd.y) > 0.98 ? SIMD3<Float>(0, 0, -1) : SIMD3<Float>(0, 1, 0)
        let camRight = simd_normalize(simd_cross(camFwd, worldUp))
        let camUp = simd_normalize(simd_cross(camRight, camFwd))

        let renderList = store.bridge.renderList()
        let env = store.worldSettings?.environment

        var sunDir = env.flatMap { $0.sunDirection.count == 3 ? simd_normalize(SIMD3<Float>($0.sunDirection[0], $0.sunDirection[1], $0.sunDirection[2])) : nil }
            ?? simd_normalize(SIMD3<Float>(0.45, 0.85, 0.35))
        var sunColor = env.flatMap { $0.sunColor.count == 3 ? SIMD3<Float>($0.sunColor[0], $0.sunColor[1], $0.sunColor[2]) : nil }
            ?? SIMD3<Float>(1.0, 0.96, 0.90)
        var sunIntensity: Float = env?.sunIntensity ?? 2.6

        if env == nil, let dirLight = renderList.lights.first(where: { $0.type == "directional" }),
           dirLight.direction.count == 3, dirLight.color.count == 3 {
            sunDir = simd_normalize(-SIMD3<Float>(dirLight.direction[0], dirLight.direction[1], dirLight.direction[2]))
            sunColor = SIMD3<Float>(dirLight.color[0], dirLight.color[1], dirLight.color[2])
            sunIntensity = dirLight.intensity
        }

        let skyZenith = env.flatMap { $0.skyZenith.count == 3 ? SIMD3<Float>($0.skyZenith[0], $0.skyZenith[1], $0.skyZenith[2]) : nil }
            ?? SIMD3<Float>(0.055, 0.105, 0.210)
        let skyHorizon = env.flatMap { $0.skyHorizon.count == 3 ? SIMD3<Float>($0.skyHorizon[0], $0.skyHorizon[1], $0.skyHorizon[2]) : nil }
            ?? SIMD3<Float>(0.240, 0.320, 0.430)
        let fogColor = env.flatMap { $0.fogColor.count == 3 ? SIMD3<Float>($0.fogColor[0], $0.fogColor[1], $0.fogColor[2]) : nil }
            ?? skyHorizon
        let fogDensity = env?.fogDensity ?? 0.06
        let wetness = env?.wetness ?? 0.0

        // Shadow View-Proj centered around camera target / active track
        let shadowCenter = SIMD3<Float>(target.x, 0.0, target.z)
        let shadowEye = shadowCenter + sunDir * 110.0
        let lightView = Self.lookAtRH(eye: shadowEye, target: shadowCenter, up: abs(sunDir.y) > 0.95 ? SIMD3<Float>(0, 0, 1) : SIMD3<Float>(0, 1, 0))
        let lightProj = Self.orthoMetal(left: -85, right: 85, bottom: -85, top: 85, nearZ: 5.0, farZ: 240.0)
        let lightVP = lightProj * lightView

        // Collect up to 8 Point Lights
        var ptPos = (SIMD4<Float>(0,0,0,0), SIMD4<Float>(0,0,0,0), SIMD4<Float>(0,0,0,0), SIMD4<Float>(0,0,0,0),
                     SIMD4<Float>(0,0,0,0), SIMD4<Float>(0,0,0,0), SIMD4<Float>(0,0,0,0), SIMD4<Float>(0,0,0,0))
        var ptCol = ptPos
        let pointLights = renderList.lights.filter { $0.type == "point" || $0.type == "spot" }.prefix(8)
        let ptArr = Array(pointLights)
        withUnsafeMutablePointer(to: &ptPos) { pPtr in
            withUnsafeMutablePointer(to: &ptCol) { cPtr in
                let pBuf = UnsafeMutableRawPointer(pPtr).assumingMemoryBound(to: SIMD4<Float>.self)
                let cBuf = UnsafeMutableRawPointer(cPtr).assumingMemoryBound(to: SIMD4<Float>.self)
                for (i, l) in ptArr.enumerated() where l.position.count == 3 && l.color.count == 3 {
                    pBuf[i] = SIMD4<Float>(l.position[0], l.position[1], l.position[2], 32.0)
                    cBuf[i] = SIMD4<Float>(l.color[0], l.color[1], l.color[2], l.intensity)
                }
            }
        }

        var frameUniforms = ZREFrameUniforms(
            viewProjMatrix: vp,
            invViewProjMatrix: vp.inverse,
            lightViewProjMatrix: lightVP,
            cameraPos: SIMD4<Float>(eye.x, eye.y, eye.z, Float(frameStart)),
            cameraRight: SIMD4<Float>(camRight.x, camRight.y, camRight.z, 0),
            cameraUp: SIMD4<Float>(camUp.x, camUp.y, camUp.z, 0),
            sunDirection: SIMD4<Float>(sunDir.x, sunDir.y, sunDir.z, sunIntensity),
            sunColor: SIMD4<Float>(sunColor.x, sunColor.y, sunColor.z, 0.95),
            skyZenith: SIMD4<Float>(skyZenith.x, skyZenith.y, skyZenith.z, fogDensity),
            skyHorizon: SIMD4<Float>(skyHorizon.x, skyHorizon.y, skyHorizon.z, wetness),
            fogColor: SIMD4<Float>(fogColor.x, fogColor.y, fogColor.z, Float(ptArr.count)),
            pointLightPosRange: ptPos,
            pointLightColorIntensity: ptCol
        )

        // Upload/cache GPU meshes up front
        struct DrawEntry {
            let item: ZRERenderItemModel
            let gpuMesh: GPUMesh
        }
        var drawEntries: [DrawEntry] = []
        drawEntries.reserveCapacity(renderList.items.count)
        for item in renderList.items where item.worldMatrix.count == 16 {
            if let gm = getOrUploadMesh(key: item.meshKey, bridge: store.bridge) {
                drawEntries.append(DrawEntry(item: item, gpuMesh: gm))
            }
        }

        // Pass 1: Directional Shadow Map Pass
        let shadowRPD = MTLRenderPassDescriptor()
        shadowRPD.depthAttachment.texture = shadowMap
        shadowRPD.depthAttachment.loadAction = .clear
        shadowRPD.depthAttachment.storeAction = .store
        shadowRPD.depthAttachment.clearDepth = 1.0

        if let sEnc = cmdBuf.makeRenderCommandEncoder(descriptor: shadowRPD) {
            sEnc.setRenderPipelineState(shadowPipeline)
            sEnc.setDepthStencilState(depthWriteLessEqual)
            sEnc.setCullMode(.none)
            sEnc.setVertexBytes(&frameUniforms, length: MemoryLayout<ZREFrameUniforms>.stride, index: 1)

            for de in drawEntries {
                if de.item.meshKey == "world:terrain" { continue } // Terrain receives shadows, doesn't self-shadow needlessly
                let wm = Self.mat4(from: de.item.worldMatrix)
                var objUniforms = ZREObjectUniforms(
                    modelMatrix: wm,
                    normalMatrix: wm,
                    baseColor: SIMD4<Float>(1, 1, 1, 1),
                    pbrParams: SIMD4<Float>(0, 0, 0, 0),
                    emissive: SIMD4<Float>(0, 0, 0, 0)
                )
                sEnc.setVertexBuffer(de.gpuMesh.vertexBuffer, offset: 0, index: 0)
                sEnc.setVertexBytes(&objUniforms, length: MemoryLayout<ZREObjectUniforms>.stride, index: 2)
                sEnc.drawIndexedPrimitives(type: .triangle, indexCount: de.gpuMesh.indexCount, indexType: .uint32, indexBuffer: de.gpuMesh.indexBuffer, indexBufferOffset: 0)
            }
            sEnc.endEncoding()
        }

        // Pass 2: Main Color + Depth Pass
        guard let enc = cmdBuf.makeRenderCommandEncoder(descriptor: rpd) else { return }

        // 2a. Sky
        enc.setRenderPipelineState(skyPipeline)
        enc.setDepthStencilState(depthNoWrite)
        enc.setTriangleFillMode(.fill)
        enc.setVertexBytes(&frameUniforms, length: MemoryLayout<ZREFrameUniforms>.stride, index: 0)
        enc.setFragmentBytes(&frameUniforms, length: MemoryLayout<ZREFrameUniforms>.stride, index: 0)
        enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)

        // 2b. PBR Meshes
        enc.setRenderPipelineState(pbrPipeline)
        enc.setDepthStencilState(depthWriteLessEqual)
        enc.setCullMode(.back)
        enc.setFrontFacing(.counterClockwise)
        enc.setTriangleFillMode(showWireframe ? .lines : .fill)
        enc.setVertexBytes(&frameUniforms, length: MemoryLayout<ZREFrameUniforms>.stride, index: 1)
        enc.setFragmentBytes(&frameUniforms, length: MemoryLayout<ZREFrameUniforms>.stride, index: 1)
        enc.setFragmentTexture(shadowMap, index: 0)
        enc.setFragmentSamplerState(shadowSampler, index: 0)
        enc.setFragmentSamplerState(textureSampler, index: 1)

        var drawCalls = 0
        var totalTris = 0
        let selectedId = store.selectedEntityId

        for de in drawEntries {
            let item = de.item
            let wm = Self.mat4(from: item.worldMatrix)
            let nm = wm.inverse.transpose
            let bc = item.baseColor.count >= 4
                ? SIMD4<Float>(item.baseColor[0], item.baseColor[1], item.baseColor[2], item.baseColor[3])
                : SIMD4<Float>(0.85, 0.85, 0.88, 1.0)
            let hasTex: Float = de.gpuMesh.albedoTexture != nil ? 1.0 : 0.0
            let em = item.emissive.count >= 3
                ? SIMD4<Float>(item.emissive[0], item.emissive[1], item.emissive[2], hasTex)
                : SIMD4<Float>(0, 0, 0, hasTex)

            var objUniforms = ZREObjectUniforms(
                modelMatrix: wm,
                normalMatrix: nm,
                baseColor: bc,
                pbrParams: SIMD4<Float>(item.metallic, item.roughness, item.clearcoat, (!store.isPlaying && item.id == selectedId) ? 1.0 : 0.0),
                emissive: em
            )

            enc.setFragmentTexture(de.gpuMesh.albedoTexture ?? fallbackWhiteTexture, index: 1)
            enc.setVertexBuffer(de.gpuMesh.vertexBuffer, offset: 0, index: 0)
            enc.setVertexBytes(&objUniforms, length: MemoryLayout<ZREObjectUniforms>.stride, index: 2)
            enc.setFragmentBytes(&objUniforms, length: MemoryLayout<ZREObjectUniforms>.stride, index: 2)
            enc.drawIndexedPrimitives(type: .triangle, indexCount: de.gpuMesh.indexCount, indexType: .uint32, indexBuffer: de.gpuMesh.indexBuffer, indexBufferOffset: 0)

            drawCalls += 1
            totalTris += de.gpuMesh.indexCount / 3
        }

        // 2c. Grid
        enc.setTriangleFillMode(.fill)
        if showGrid && !store.isPlaying {
            enc.setRenderPipelineState(gridPipeline)
            enc.setDepthStencilState(depthWriteLessEqual)
            enc.setCullMode(.none)
            enc.setVertexBytes(&frameUniforms, length: MemoryLayout<ZREFrameUniforms>.stride, index: 0)
            enc.setFragmentBytes(&frameUniforms, length: MemoryLayout<ZREFrameUniforms>.stride, index: 0)
            enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
        }

        // 2d-particles. Instanced Particle Billboards
        let rawParticles = store.bridge.particleInstances()
        if !rawParticles.isEmpty {
            var gpuParticles = rawParticles.map { p in
                ZREParticleGPU(
                    posSize: SIMD4<Float>(p.pos.0, p.pos.1, p.pos.2, p.size),
                    color: SIMD4<Float>(p.color.0, p.color.1, p.color.2, p.color.3)
                )
            }
            enc.setRenderPipelineState(particlePipeline)
            enc.setDepthStencilState(depthNoWrite)
            enc.setCullMode(.none)
            enc.setVertexBytes(&gpuParticles, length: gpuParticles.count * MemoryLayout<ZREParticleGPU>.stride, index: 0)
            enc.setVertexBytes(&frameUniforms, length: MemoryLayout<ZREFrameUniforms>.stride, index: 1)
            enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6, instanceCount: gpuParticles.count)
            drawCalls += 1
            totalTris += gpuParticles.count * 2
        }

        // 2e. Racing Line & Checkpoints Debug Overlay + 3D Gizmo
        var overlayVerts: [GizmoVertex] = []
        if !store.isPlaying && showTrackDebug, let dbg = store.trackDebug {
            let lineColor = SIMD4<Float>(0.20, 0.85, 0.98, 0.78)
            for i in 0..<max(dbg.racingLine.count - 1, 0) {
                let a = dbg.racingLine[i], b = dbg.racingLine[i + 1]
                if a.count == 3 && b.count == 3 {
                    overlayVerts.append(GizmoVertex(pos: SIMD3<Float>(a[0], a[1], a[2]), color: lineColor))
                    overlayVerts.append(GizmoVertex(pos: SIMD3<Float>(b[0], b[1], b[2]), color: lineColor))
                }
            }
            if dbg.closedLoop, let first = dbg.racingLine.first, let last = dbg.racingLine.last, first.count == 3, last.count == 3 {
                overlayVerts.append(GizmoVertex(pos: SIMD3<Float>(last[0], last[1], last[2]), color: lineColor))
                overlayVerts.append(GizmoVertex(pos: SIMD3<Float>(first[0], first[1], first[2]), color: lineColor))
            }
            for cp in dbg.checkpoints {
                let cpCol = cp.index == 0 ? SIMD4<Float>(0.25, 0.95, 0.45, 0.9) : SIMD4<Float>(0.98, 0.68, 0.16, 0.85)
                overlayVerts.append(GizmoVertex(pos: SIMD3<Float>(cp.x, cp.y, cp.z), color: cpCol))
                overlayVerts.append(GizmoVertex(pos: SIMD3<Float>(cp.x, cp.y + 3.2, cp.z), color: cpCol))
            }
        }

        if !store.isPlaying, let selId = selectedId,
           let wm = store.bridge.worldMatrix(for: selId) {
            let origin = SIMD3<Float>(wm.columns.3.x, wm.columns.3.y, wm.columns.3.z)
            let dist = max(simd_length(origin - eye), 1.5)
            let len = dist * 0.16

            let cX = activeAxis == .x ? SIMD4<Float>(1, 0.92, 0.2, 1) : SIMD4<Float>(0.96, 0.24, 0.24, 1)
            let cY = activeAxis == .y ? SIMD4<Float>(1, 0.92, 0.2, 1) : SIMD4<Float>(0.24, 0.90, 0.36, 1)
            let cZ = activeAxis == .z ? SIMD4<Float>(1, 0.92, 0.2, 1) : SIMD4<Float>(0.26, 0.56, 0.98, 1)

            overlayVerts.append(GizmoVertex(pos: origin, color: cX))
            overlayVerts.append(GizmoVertex(pos: origin + SIMD3<Float>(len, 0, 0), color: cX))
            overlayVerts.append(GizmoVertex(pos: origin, color: cY))
            overlayVerts.append(GizmoVertex(pos: origin + SIMD3<Float>(0, len, 0), color: cY))
            overlayVerts.append(GizmoVertex(pos: origin, color: cZ))
            overlayVerts.append(GizmoVertex(pos: origin + SIMD3<Float>(0, 0, len), color: cZ))
        }

        if !overlayVerts.isEmpty {
            enc.setRenderPipelineState(gizmoPipeline)
            enc.setDepthStencilState(depthAlwaysNoWrite)
            enc.setVertexBytes(&overlayVerts, length: overlayVerts.count * MemoryLayout<GizmoVertex>.stride, index: 0)
            enc.setVertexBytes(&frameUniforms, length: MemoryLayout<ZREFrameUniforms>.stride, index: 1)
            enc.drawPrimitives(type: .line, vertexStart: 0, vertexCount: overlayVerts.count)
        }

        enc.endEncoding()
        cmdBuf.present(drawable)
        cmdBuf.commit()

        let cpuMs = (CACurrentMediaTime() - frameStart) * 1000.0
        smoothedCpuMs = smoothedCpuMs * 0.9 + cpuMs * 0.1
        if frameStart - lastTelemetryPublish > 0.25 {
            lastTelemetryPublish = frameStart
            let stats = ZREProfilerStats(
                fps: Double(1.0 / max(dt, 0.001)),
                cpuFrameMs: smoothedCpuMs,
                drawCalls: drawCalls,
                triangles: totalTris,
                gpuName: device.name,
                sampleCount: effectiveSampleCount
            )
            Task { @MainActor [weak store] in
                store?.updateProfilerStats(stats)
            }
        }
    }

    // MARK: - Ray Picking & Gizmo Interaction

    func screenPointToRay(point: CGPoint) -> (origin: SIMD3<Float>, dir: SIMD3<Float>)? {
        guard let store, viewportSize.width > 1, viewportSize.height > 1 else { return nil }
        let aspect = Float(viewportSize.width / viewportSize.height)
        let (eye, target) = currentCameraEyeAndTarget(store: store)
        let (_, _, vp) = computeViewProj(eye: eye, target: target, aspect: aspect)
        let invVP = vp.inverse

        let ndcX = Float(point.x / viewportSize.width) * 2.0 - 1.0
        let ndcY = 1.0 - Float(point.y / viewportSize.height) * 2.0
        let near4 = invVP * SIMD4<Float>(ndcX, ndcY, 0.0, 1.0)
        let far4 = invVP * SIMD4<Float>(ndcX, ndcY, 1.0, 1.0)
        let nearW = SIMD3<Float>(near4.x, near4.y, near4.z) / max(abs(near4.w), 1e-5)
        let farW = SIMD3<Float>(far4.x, far4.y, far4.z) / max(abs(far4.w), 1e-5)
        return (nearW, simd_normalize(farW - nearW))
    }

    private func projectToScreen(_ worldPos: SIMD3<Float>, vp: simd_float4x4) -> CGPoint? {
        let clip = vp * SIMD4<Float>(worldPos, 1.0)
        if clip.w <= 0.001 { return nil }
        let ndc = SIMD2<Float>(clip.x / clip.w, clip.y / clip.w)
        let x = (Double(ndc.x) * 0.5 + 0.5) * Double(viewportSize.width)
        let y = (0.5 - Double(ndc.y) * 0.5) * Double(viewportSize.height)
        return CGPoint(x: x, y: y)
    }

    private func hitTestGizmo(at point: CGPoint) -> ZREAxis {
        guard let store, !store.isPlaying, let selId = store.selectedEntityId,
              let wm = store.bridge.worldMatrix(for: selId),
              viewportSize.width > 1, viewportSize.height > 1 else {
            return .none
        }
        let origin = SIMD3<Float>(wm.columns.3.x, wm.columns.3.y, wm.columns.3.z)
        let aspect = Float(viewportSize.width / viewportSize.height)
        let (eye, target) = currentCameraEyeAndTarget(store: store)
        let (_, _, vp) = computeViewProj(eye: eye, target: target, aspect: aspect)

        let dist = max(simd_length(origin - eye), 1.5)
        let len = dist * 0.16
        guard let p0 = projectToScreen(origin, vp: vp) else { return .none }

        let axes: [(ZREAxis, SIMD3<Float>)] = [
            (.x, origin + SIMD3<Float>(len, 0, 0)),
            (.y, origin + SIMD3<Float>(0, len, 0)),
            (.z, origin + SIMD3<Float>(0, 0, len))
        ]
        var bestAxis: ZREAxis = .none
        var bestDist: CGFloat = 30.0
        for (ax, endW) in axes {
            guard let p1 = projectToScreen(endW, vp: vp) else { continue }
            let d = Self.distancePointToSegment(p: point, a: p0, b: p1)
            if d < bestDist {
                bestDist = d
                bestAxis = ax
            }
        }
        return bestAxis
    }

    func handleTap(at point: CGPoint) {
        guard let store, !store.isPlaying else { return }
        if let ray = screenPointToRay(point: point) {
            let hitId = store.bridge.pickRay(origin: ray.origin, dir: ray.dir)
            store.selectEntity(hitId == 0 ? nil : hitId)
        }
    }

    func handleDoubleTap(at point: CGPoint) {
        guard let store, !store.isPlaying else { return }
        if let ray = screenPointToRay(point: point) {
            let hitId = store.bridge.pickRay(origin: ray.origin, dir: ray.dir)
            if hitId != 0 {
                store.selectEntity(hitId)
                if let wm = store.bridge.worldMatrix(for: hitId) {
                    focusOn(position: SIMD3<Float>(wm.columns.3.x, wm.columns.3.y, wm.columns.3.z))
                }
            }
        }
    }

    func beginDrag(at point: CGPoint) -> Bool {
        guard let store else { return false }
        let canOrbit = !store.isPlaying || store.isPhotoMode || store.isReplaying
        guard canOrbit else { return false }
        if !store.isPlaying {
            let ax = hitTestGizmo(at: point)
            if ax != .none, let sel = store.selectedEntity {
                activeAxis = ax
                dragStartEntityId = sel.id
                dragStartTransform = sel.transform
                dragLastPoint = point
                return true
            }
        }
        activeAxis = .none
        dragLastPoint = point
        return false
    }

    func updateDrag(at point: CGPoint) {
        let dx = Float(point.x - dragLastPoint.x)
        let dy = Float(point.y - dragLastPoint.y)
        dragLastPoint = point

        guard let store else { return }
        if activeAxis != .none, dragStartEntityId != 0, let ent = store.entities.first(where: { $0.id == dragStartEntityId }) {
            let aspect = Float(viewportSize.width / max(viewportSize.height, 1.0))
            let (eye, target) = currentCameraEyeAndTarget(store: store)
            let (_, _, vp) = computeViewProj(eye: eye, target: target, aspect: aspect)

            let pos = SIMD3<Float>(ent.transform.position[0], ent.transform.position[1], ent.transform.position[2])
            let rot = SIMD3<Float>(ent.transform.rotationDeg[0], ent.transform.rotationDeg[1], ent.transform.rotationDeg[2])
            let scl = SIMD3<Float>(ent.transform.scale[0], ent.transform.scale[1], ent.transform.scale[2])

            let axisVec: SIMD3<Float>
            switch activeAxis {
            case .x: axisVec = SIMD3<Float>(1, 0, 0)
            case .y: axisVec = SIMD3<Float>(0, 1, 0)
            case .z: axisVec = SIMD3<Float>(0, 0, 1)
            case .none: return
            }

            let dist = max(simd_length(pos - eye), 1.5)
            let worldStep = dist * 0.0022
            var signedDelta = dx
            if let p0 = projectToScreen(pos, vp: vp),
               let p1 = projectToScreen(pos + axisVec, vp: vp) {
                let sDir = CGVector(dx: p1.x - p0.x, dy: p1.y - p0.y)
                let len = hypot(sDir.dx, sDir.dy)
                if len > 1e-3 {
                    let dotScreen = (Double(dx) * sDir.dx + Double(dy) * sDir.dy) / len
                    signedDelta = Float(dotScreen)
                }
            }

            var newPos = pos
            var newRot = rot
            var newScl = scl

            switch store.gizmoMode {
            case .translate:
                var delta = signedDelta * worldStep
                if store.snapEnabled { delta = (delta / 0.25).rounded() * 0.25 }
                newPos += axisVec * delta
            case .rotate:
                newRot += axisVec * (dx * 0.45)
            case .scale:
                newScl += axisVec * (signedDelta * 0.01)
                newScl = simd_max(newScl, SIMD3<Float>(0.05, 0.05, 0.05))
            }

            _ = store.bridge.setTransform(dragStartEntityId, position: newPos, rotationDeg: newRot, scale: newScl, recordUndo: false)
            store.refreshSceneState(updateSelection: true)
            return
        }

        if cameraPreset != .perspective { cameraPreset = .perspective; isOrthographic = false }
        cameraYaw -= dx * 0.007
        cameraPitch = simd_clamp(cameraPitch + dy * 0.007, -1.45, 1.45)
    }

    func endDrag() {
        defer {
            activeAxis = .none
            dragStartEntityId = 0
            dragStartTransform = nil
        }
        guard let store, activeAxis != .none, dragStartEntityId != 0,
              let startTr = dragStartTransform,
              let currentEnt = store.entities.first(where: { $0.id == dragStartEntityId }) else {
            return
        }
        let finalTr = currentEnt.transform
        _ = store.bridge.setTransform(
            dragStartEntityId,
            position: SIMD3<Float>(startTr.position[0], startTr.position[1], startTr.position[2]),
            rotationDeg: SIMD3<Float>(startTr.rotationDeg[0], startTr.rotationDeg[1], startTr.rotationDeg[2]),
            scale: SIMD3<Float>(startTr.scale[0], startTr.scale[1], startTr.scale[2]),
            recordUndo: false
        )
        _ = store.bridge.setTransform(
            dragStartEntityId,
            position: SIMD3<Float>(finalTr.position[0], finalTr.position[1], finalTr.position[2]),
            rotationDeg: SIMD3<Float>(finalTr.rotationDeg[0], finalTr.rotationDeg[1], finalTr.rotationDeg[2]),
            scale: SIMD3<Float>(finalTr.scale[0], finalTr.scale[1], finalTr.scale[2]),
            recordUndo: true
        )
        store.refreshSceneState()
    }

    func panCamera(dx: Float, dy: Float) {
        let cy = cos(cameraYaw), sy = sin(cameraYaw)
        let right = SIMD3<Float>(cy, 0, -sy)
        let up = SIMD3<Float>(0, 1, 0)
        let speed = cameraDistance * 0.0018
        cameraTarget -= right * (dx * speed)
        cameraTarget += up * (dy * speed)
    }

    func zoomCamera(scaleFactor: Float) {
        cameraDistance = simd_clamp(cameraDistance / max(scaleFactor, 0.1), 1.5, 280.0)
    }

    // MARK: - Matrix Helpers

    private static func mat4(from a: [Float]) -> simd_float4x4 {
        simd_float4x4(columns: (
            SIMD4<Float>(a[0], a[1], a[2], a[3]),
            SIMD4<Float>(a[4], a[5], a[6], a[7]),
            SIMD4<Float>(a[8], a[9], a[10], a[11]),
            SIMD4<Float>(a[12], a[13], a[14], a[15])
        ))
    }

    private static func perspectiveMetal(fovYRad: Float, aspect: Float, nearZ: Float, farZ: Float) -> simd_float4x4 {
        let f = 1.0 / tan(fovYRad * 0.5)
        return simd_float4x4(columns: (
            SIMD4<Float>(f / aspect, 0, 0, 0),
            SIMD4<Float>(0, f, 0, 0),
            SIMD4<Float>(0, 0, farZ / (nearZ - farZ), -1),
            SIMD4<Float>(0, 0, (nearZ * farZ) / (nearZ - farZ), 0)
        ))
    }

    private static func orthoMetal(left: Float, right: Float, bottom: Float, top: Float, nearZ: Float, farZ: Float) -> simd_float4x4 {
        let w = right - left
        let h = top - bottom
        let d = nearZ - farZ
        return simd_float4x4(columns: (
            SIMD4<Float>(2.0 / w, 0, 0, 0),
            SIMD4<Float>(0, 2.0 / h, 0, 0),
            SIMD4<Float>(0, 0, 1.0 / d, 0),
            SIMD4<Float>(-(right + left) / w, -(top + bottom) / h, nearZ / d, 1)
        ))
    }

    private static func lookAtRH(eye: SIMD3<Float>, target: SIMD3<Float>, up: SIMD3<Float>) -> simd_float4x4 {
        let z = simd_normalize(eye - target)
        let x = simd_normalize(simd_cross(up, z))
        let y = simd_cross(z, x)
        return simd_float4x4(columns: (
            SIMD4<Float>(x.x, y.x, z.x, 0),
            SIMD4<Float>(x.y, y.y, z.y, 0),
            SIMD4<Float>(x.z, y.z, z.z, 0),
            SIMD4<Float>(-simd_dot(x, eye), -simd_dot(y, eye), -simd_dot(z, eye), 1)
        ))
    }

    private static func distancePointToSegment(p: CGPoint, a: CGPoint, b: CGPoint) -> CGFloat {
        let abx = b.x - a.x, aby = b.y - a.y
        let len2 = abx * abx + aby * aby
        if len2 < 1e-4 { return hypot(p.x - a.x, p.y - a.y) }
        let t = max(0, min(1, ((p.x - a.x) * abx + (p.y - a.y) * aby) / len2))
        let cx = a.x + t * abx, cy = a.y + t * aby
        return hypot(p.x - cx, p.y - cy)
    }
}
