import Foundation
import Metal

struct ZREProjectSummary: Identifiable, Hashable {
    var id: String { path }
    var name: String
    var templateName: String
    var graphicsPreset: String
    var engineVersion: String
    var path: String
    var modifiedAt: Date
    var sizeBytes: UInt64
    var hasRecovery: Bool
}

enum ProjectManager {
    static let templates: [(name: String, subtitle: String, icon: String)] = [
        ("Test Track", "Straight pad with curbs, start gate & drivable GT prototype", "road.lanes"),
        ("Circuit Racing", "Simulation-tuned GT setup ready for lap & sector authoring", "flag.checkered"),
        ("Drift Course", "High-angle steering & reduced lateral grip for drift tuning", "wind"),
        ("Drag Strip", "High-torque, high-traction launch setup", "gauge.with.needle.fill"),
        ("Empty Scene", "Clean viewport with sun light & main camera", "cube.transparent")
    ]

    static var projectsRootURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let dir = docs.appendingPathComponent("ZREProjects", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    static func sanitizeFolderName(_ raw: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_ "))
        let filtered = raw.unicodeScalars.map { allowed.contains($0) ? Character($0) : "-" }
        let trimmed = String(filtered).trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "UntitledRacingGame" : trimmed
    }

    static func uniqueProjectURL(for projectName: String) -> URL {
        let base = sanitizeFolderName(projectName)
        var candidate = projectsRootURL.appendingPathComponent("\(base).zreproj", isDirectory: true)
        var idx = 2
        while FileManager.default.fileExists(atPath: candidate.path) {
            candidate = projectsRootURL.appendingPathComponent("\(base)-\(idx).zreproj", isDirectory: true)
            idx += 1
        }
        return candidate
    }

    static func listProjects() -> [ZREProjectSummary] {
        let fm = FileManager.default
        guard let entries = try? fm.contentsOfDirectory(
            at: projectsRootURL,
            includingPropertiesForKeys: [.contentModificationDateKey, .isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        var list: [ZREProjectSummary] = []
        for url in entries where url.pathExtension == "zreproj" {
            let manifestURL = url.appendingPathComponent("ZREProject.json")
            guard let data = try? Data(contentsOf: manifestURL),
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                continue
            }
            let name = (json["name"] as? String) ?? url.deletingPathExtension().lastPathComponent
            let tmpl = (json["templateName"] as? String) ?? "Test Track"
            let preset = (json["graphicsPreset"] as? String) ?? "Cinematic"
            let ver = (json["engineVersion"] as? String) ?? "0.1.0"
            let attrs = try? fm.attributesOfItem(atPath: manifestURL.path)
            let modDate = (attrs?[.modificationDate] as? Date) ?? Date()
            let size = directorySize(url: url)
            let recovery = fm.fileExists(atPath: url.appendingPathComponent("Backups/recovery.json").path)

            list.append(ZREProjectSummary(
                name: name,
                templateName: tmpl,
                graphicsPreset: preset,
                engineVersion: ver,
                path: url.path,
                modifiedAt: modDate,
                sizeBytes: size,
                hasRecovery: recovery
            ))
        }

        return list.sorted { $0.modifiedAt > $1.modifiedAt }
    }

    static func duplicateProject(at path: String) -> URL? {
        let src = URL(fileURLWithPath: path)
        let baseName = src.deletingPathExtension().lastPathComponent + " Copy"
        let dst = uniqueProjectURL(for: baseName)
        do {
            try FileManager.default.copyItem(at: src, to: dst)
            return dst
        } catch {
            return nil
        }
    }

    static func deleteProject(at path: String) -> Bool {
        do {
            try FileManager.default.removeItem(atPath: path)
            return true
        } catch {
            return false
        }
    }

    static func directorySize(url: URL) -> UInt64 {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey], options: []) else {
            return 0
        }
        var total: UInt64 = 0
        for case let fileURL as URL in enumerator {
            if let sz = try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                total += UInt64(sz)
            }
        }
        return total
    }

    static func formatBytes(_ bytes: UInt64) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(bytes))
    }

    static func deviceDiagnostics() -> [(String, String)] {
        var rows: [(String, String)] = []
        if let dev = MTLCreateSystemDefaultDevice() {
            rows.append(("Metal GPU", dev.name))
            rows.append(("Apple7+ Family", dev.supportsFamily(.apple7) ? "Supported" : "No"))
            rows.append(("MSAA 4x", dev.supportsTextureSampleCount(4) ? "Supported" : "Fallback 1x"))
            rows.append(("Recommended Max Working Set", formatBytes(dev.recommendedMaxWorkingSetSize)))
        } else {
            rows.append(("Metal GPU", "Unavailable"))
        }
        rows.append(("Physical Memory", formatBytes(ProcessInfo.processInfo.physicalMemory)))
        rows.append(("OS Version", ProcessInfo.processInfo.operatingSystemVersionString))
        return rows
    }
}
