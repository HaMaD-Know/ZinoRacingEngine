import Foundation
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct DocumentPickerView: UIViewControllerRepresentable {
    var onPickURL: (URL) -> Void
    var onCancel: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onPickURL: onPickURL, onCancel: onCancel)
    }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        var types: [UTType] = [.data, .item]
        if let glb = UTType(filenameExtension: "glb") { types.insert(glb, at: 0) }
        if let gltf = UTType(filenameExtension: "gltf") { types.insert(gltf, at: 0) }
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: false)
        picker.allowsMultipleSelection = false
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onPickURL: (URL) -> Void
        let onCancel: () -> Void

        init(onPickURL: @escaping (URL) -> Void, onCancel: @escaping () -> Void) {
            self.onPickURL = onPickURL
            self.onCancel = onCancel
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            guard let url = urls.first else {
                onCancel()
                return
            }
            onPickURL(url)
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            onCancel()
        }
    }
}

enum AssetImportService {
    static func importSecurityScopedFile(url: URL,
                                         bridge: ZREEngineBridge,
                                         projectDir: String,
                                         provider: String = "My Files",
                                         sourceUrl: String = "",
                                         license: String = "User Owned",
                                         attribution: String = "") -> ZREImportResultModel {
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed { url.stopAccessingSecurityScopedResource() }
        }

        // Copy to temporary staging path so C++ core can inspect binary signature safely inside sandbox
        let tempDir = FileManager.default.temporaryDirectory
        let stagedURL = tempDir.appendingPathComponent(UUID().uuidString + "_" + url.lastPathComponent)
        do {
            if FileManager.default.fileExists(atPath: stagedURL.path) {
                try FileManager.default.removeItem(at: stagedURL)
            }
            try FileManager.default.copyItem(at: url, to: stagedURL)
        } catch {
            return ZREImportResultModel(success: false, error: "File access failed: \(error.localizedDescription)")
        }
        defer {
            try? FileManager.default.removeItem(at: stagedURL)
        }

        let result = bridge.importAsset(
            path: stagedURL.path,
            provider: provider,
            sourceUrl: sourceUrl,
            license: license,
            attribution: attribution
        )

        if result.success, let guid = result.guid, let relThumb = result.relativeThumbnailPath {
            let thumbURL = URL(fileURLWithPath: projectDir).appendingPathComponent(relThumb)
            generateMeshThumbnail(meshKey: "asset:\(guid)", bridge: bridge, outputURL: thumbURL)
        }
        return result
    }

    static func generateMeshThumbnail(meshKey: String, bridge: ZREEngineBridge, outputURL: URL) {
        guard let meshView = bridge.meshView(for: meshKey),
              meshView.vertexCount > 0,
              let verts = meshView.vertices,
              let indices = meshView.indices else {
            return
        }

        let size: CGFloat = 256
        let bMin = SIMD3<Float>(meshView.boundsMin.0, meshView.boundsMin.1, meshView.boundsMin.2)
        let bMax = SIMD3<Float>(meshView.boundsMax.0, meshView.boundsMax.1, meshView.boundsMax.2)
        let center = (bMin + bMax) * 0.5
        let extent = max(max(bMax.x - bMin.x, bMax.y - bMin.y), max(bMax.z - bMin.z, 0.001))
        let scale = Float(size * 0.62) / extent

        let yaw: Float = 0.62
        let pitch: Float = 0.42
        let cy = cos(yaw), sy = sin(yaw)
        let cp = cos(pitch), sp = sin(pitch)

        func project(_ p: SIMD3<Float>) -> (CGPoint, Float) {
            let v = p - center
            let x1 = v.x * cy - v.z * sy
            let z1 = v.x * sy + v.z * cy
            let y2 = v.y * cp - z1 * sp
            let z2 = v.y * sp + z1 * cp
            return (CGPoint(x: Double(size * 0.5) + Double(x1 * scale),
                            y: Double(size * 0.52) - Double(y2 * scale)), z2)
        }

        struct Tri {
            var p0: CGPoint
            var p1: CGPoint
            var p2: CGPoint
            var z: Float
            var shade: CGFloat
        }

        let triCount = Int(meshView.indexCount / 3)
        let step = max(1, triCount / 1800) // Cap thumbnail triangles for instant UI responsiveness
        var tris: [Tri] = []
        tris.reserveCapacity(min(triCount, 1800))
        let lightDir = simd_normalize(SIMD3<Float>(0.5, 0.85, 0.4))

        for t in stride(from: 0, to: triCount, by: step) {
            let i0 = Int(indices[t * 3 + 0])
            let i1 = Int(indices[t * 3 + 1])
            let i2 = Int(indices[t * 3 + 2])
            guard i0 < meshView.vertexCount, i1 < meshView.vertexCount, i2 < meshView.vertexCount else { continue }

            let v0 = verts[i0]
            let v1 = verts[i1]
            let v2 = verts[i2]
            let p0w = SIMD3<Float>(v0.pos.0, v0.pos.1, v0.pos.2)
            let p1w = SIMD3<Float>(v1.pos.0, v1.pos.1, v1.pos.2)
            let p2w = SIMD3<Float>(v2.pos.0, v2.pos.1, v2.pos.2)
            let n = simd_normalize(simd_cross(p1w - p0w, p2w - p0w))
            let shade = CGFloat(0.28 + 0.72 * max(simd_dot(n, lightDir), 0.0))

            let (p0, z0) = project(p0w)
            let (p1, z1) = project(p1w)
            let (p2, z2) = project(p2w)
            tris.append(Tri(p0: p0, p1: p1, p2: p2, z: (z0 + z1 + z2) / 3.0, shade: shade))
        }
        tris.sort { $0.z < $1.z }

        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        let img = renderer.image { ctx in
            let cg = ctx.cgContext
            cg.setFillColor(UIColor(red: 0.11, green: 0.12, blue: 0.15, alpha: 1.0).cgColor)
            cg.fill(CGRect(x: 0, y: 0, width: size, height: size))

            for tri in tris {
                cg.beginPath()
                cg.move(to: tri.p0)
                cg.addLine(to: tri.p1)
                cg.addLine(to: tri.p2)
                cg.closePath()
                cg.setFillColor(UIColor(red: 0.72 * tri.shade, green: 0.76 * tri.shade, blue: 0.84 * tri.shade, alpha: 1.0).cgColor)
                cg.fillPath()
            }
        }

        if let data = img.pngData() {
            try? FileManager.default.createDirectory(at: outputURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: outputURL, options: .atomic)
        }
    }
}
