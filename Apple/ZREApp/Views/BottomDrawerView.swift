import SwiftUI
import UIKit

struct BottomDrawerView: View {
    @ObservedObject var store: EditorStore
    @ObservedObject private var buildWorker: BuildWorkerService
    @StateObject private var toolbox = ToolboxService()
    @State private var assetMode: Int = 0
    @State private var logFilter: String = "all"
    @State private var logSearch: String = ""
    @State private var sketchfabTokenDraft: String = ""

    init(store: EditorStore) {
        self.store = store
        self._buildWorker = ObservedObject(wrappedValue: store.buildWorker)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                drawerTabButton("Assets (\(store.assets.count))", icon: "shippingbox.fill", index: 0)
                drawerTabButton("Console (\(store.logs.count))", icon: "terminal.fill", index: 1)
                drawerTabButton("Profiler", icon: "gauge.with.dots.needle.67percent", index: 2)
                drawerTabButton("Build Center", icon: "hammer.fill", index: 3)
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(ZRETheme.panelHeader)
            .overlay(Rectangle().fill(ZRETheme.border).frame(height: 1), alignment: .bottom)

            Group {
                switch store.activeDrawerTab {
                case 0: assetsTab
                case 1: consoleTab
                case 2: profilerTab
                default: buildCenterTab
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(ZRETheme.panelBg)
        }
        .overlay(Rectangle().fill(ZRETheme.border).frame(height: 1), alignment: .top)
    }

    private func drawerTabButton(_ title: String, icon: String, index: Int) -> some View {
        let active = store.activeDrawerTab == index
        return Button {
            store.activeDrawerTab = index
        } label: {
            Label(title, systemImage: icon)
                .font(.caption.weight(active ? .semibold : .medium))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(active ? ZRETheme.accentRed.opacity(0.24) : Color.clear)
                .foregroundColor(active ? ZRETheme.textPrimary : ZRETheme.textSecondary)
                .cornerRadius(7)
        }
    }

    // MARK: - Assets Tab

    private var assetsTab: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Picker("", selection: $assetMode) {
                    Text("Project Assets").tag(0)
                    Text("ZRE Toolbox (Online)").tag(1)
                }
                .pickerStyle(.segmented)
                .frame(width: 280)

                Button {
                    store.showImportPicker = true
                } label: {
                    Label("Import from Files (.glb / .gltf)", systemImage: "folder.badge.plus")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(ZRETheme.accentCyan.opacity(0.22))
                        .foregroundColor(ZRETheme.accentCyan)
                        .cornerRadius(8)
                }

                Spacer()
                if assetMode == 1 && toolbox.selectedProvider == .polyHaven {
                    Text("Powered by Poly Haven")
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(ZRETheme.accentAmber)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .overlay(Rectangle().fill(ZRETheme.border).frame(height: 1), alignment: .bottom)

            if assetMode == 0 {
                projectAssetsGrid
            } else {
                toolboxView
            }
        }
    }

    private var projectAssetsGrid: some View {
        Group {
            if store.assets.isEmpty {
                VStack(spacing: 6) {
                    Text("No imported assets in this project yet.")
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(ZRETheme.textPrimary)
                    Text("Use 'Import from Files' to load a .glb / .gltf model from iPad Files, or download CC0 models from ZRE Toolbox.")
                        .font(.caption)
                        .foregroundColor(ZRETheme.textSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(.horizontal, showsIndicators: true) {
                    HStack(spacing: 12) {
                        ForEach(store.assets) { asset in
                            assetCard(asset)
                        }
                    }
                    .padding(12)
                }
            }
        }
    }

    private func assetCard(_ asset: ZREAssetModel) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                if let rootDir = store.currentProject?.rootDir,
                   let uiImg = UIImage(contentsOfFile: URL(fileURLWithPath: rootDir).appendingPathComponent(asset.relativeThumbnailPath).path) {
                    Image(uiImage: uiImg)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 64, height: 64)
                        .cornerRadius(8)
                } else {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(ZRETheme.bgDark)
                            .frame(width: 64, height: 64)
                        Image(systemName: "cube.fill")
                            .foregroundColor(ZRETheme.accentCyan)
                    }
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(asset.name)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(ZRETheme.textPrimary)
                        .lineLimit(1)
                    Text("\(asset.triangleCount) tris • \(ProjectManager.formatBytes(asset.fileSizeBytes))")
                        .font(.caption2)
                        .foregroundColor(ZRETheme.textSecondary)
                    Text("\(asset.sourceProvider) • \(asset.license)")
                        .font(.caption2)
                        .foregroundColor(ZRETheme.accentAmber)
                        .lineLimit(1)
                }
            }

            Button {
                store.placeAssetInScene(asset)
            } label: {
                Label("Place in Scene", systemImage: "plus.square.on.square")
                    .font(.caption2.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5)
                    .background(ZRETheme.accentRed)
                    .foregroundColor(.white)
                    .cornerRadius(6)
            }
        }
        .padding(8)
        .frame(width: 220)
        .background(ZRETheme.surfaceElevated)
        .cornerRadius(10)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(ZRETheme.border, lineWidth: 1))
    }

    private var toolboxView: some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                Picker("Provider", selection: $toolbox.selectedProvider) {
                    ForEach(ToolboxProviderKind.allCases) { p in
                        Text(p.rawValue).tag(p)
                    }
                }
                .pickerStyle(.menu)

                TextField("Search models / materials...", text: $toolbox.query)
                    .textFieldStyle(.roundedBorder)
                    .font(.caption)
                    .frame(maxWidth: 230)
                    .onSubmit {
                        Task { await toolbox.search() }
                    }

                Button {
                    Task { await toolbox.search() }
                } label: {
                    if toolbox.isLoading {
                        ProgressView().scaleEffect(0.7)
                    } else {
                        Label("Search", systemImage: "magnifyingglass")
                            .font(.caption.weight(.semibold))
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(ZRETheme.accentRed)
                .foregroundColor(.white)
                .cornerRadius(7)

                if toolbox.selectedProvider == .sketchfab {
                    if toolbox.sketchfabConnected {
                        Button("Disconnect Keychain") { toolbox.clearSketchfabToken() }
                            .font(.caption2.weight(.semibold))
                            .foregroundColor(ZRETheme.accentRed)
                    } else {
                        SecureField("Sketchfab API/OAuth Token", text: $sketchfabTokenDraft)
                            .textFieldStyle(.roundedBorder)
                            .font(.caption2)
                            .frame(width: 170)
                        Button("Save") {
                            toolbox.saveSketchfabToken(sketchfabTokenDraft)
                            sketchfabTokenDraft = ""
                        }
                        .font(.caption2.weight(.semibold))
                    }
                }

                Text(toolbox.statusMessage)
                    .font(.caption2)
                    .foregroundColor(ZRETheme.textSecondary)
                    .lineLimit(1)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.top, 6)

            ScrollView(.horizontal, showsIndicators: true) {
                HStack(spacing: 10) {
                    ForEach(toolbox.results) { item in
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 8) {
                                AsyncImage(url: item.thumbnailUrl) { phase in
                                    if let img = phase.image {
                                        img.resizable().scaledToFill()
                                    } else {
                                        ZRETheme.bgDark
                                    }
                                }
                                .frame(width: 50, height: 50)
                                .cornerRadius(7)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title)
                                        .font(.caption.weight(.semibold))
                                        .lineLimit(1)
                                    Text(item.creator)
                                        .font(.caption2)
                                        .foregroundColor(ZRETheme.textSecondary)
                                        .lineLimit(1)
                                    Text(item.license)
                                        .font(.caption2.weight(.semibold))
                                        .foregroundColor(ZRETheme.accentGreen)
                                }
                            }

                            if item.provider == "Poly Haven" {
                                Button {
                                    guard let rootDir = store.currentProject?.rootDir else { return }
                                    Task {
                                        let res = await toolbox.downloadAndImportPolyHavenModel(item, bridge: store.bridge, projectDir: rootDir)
                                        if res.success {
                                            store.renderer?.invalidateMeshCache()
                                            store.refreshAll()
                                            store.showToast("Downloaded '\(item.title)'")
                                        } else {
                                            store.showToast(res.error ?? "Download failed")
                                        }
                                    }
                                } label: {
                                    Text(toolbox.downloadingAssetId == item.id ? "Downloading..." : "Download & Import")
                                        .font(.caption2.weight(.semibold))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 5)
                                        .background(ZRETheme.accentCyan.opacity(0.24))
                                        .foregroundColor(ZRETheme.accentCyan)
                                        .cornerRadius(6)
                                }
                                .disabled(toolbox.downloadingAssetId != nil)
                            } else if let url = URL(string: item.sourceUrl) {
                                Link("Open Official Page", destination: url)
                                    .font(.caption2.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 5)
                                    .background(ZRETheme.accentAmber.opacity(0.22))
                                    .foregroundColor(ZRETheme.accentAmber)
                                    .cornerRadius(6)
                            }
                        }
                        .padding(8)
                        .frame(width: 215)
                        .background(ZRETheme.surfaceElevated)
                        .cornerRadius(10)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(ZRETheme.border, lineWidth: 1))
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 8)
            }
        }
    }

    // MARK: - Console Tab

    private var consoleTab: some View {
        let filtered = store.logs.filter { entry in
            let levelOk = (logFilter == "all") || (entry.level == logFilter)
            let q = logSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let textOk = q.isEmpty || entry.message.lowercased().contains(q) || entry.category.lowercased().contains(q)
            return levelOk && textOk
        }

        return VStack(spacing: 0) {
            HStack(spacing: 8) {
                Picker("Filter", selection: $logFilter) {
                    Text("All").tag("all")
                    Text("Info").tag("info")
                    Text("Warnings").tag("warning")
                    Text("Errors").tag("error")
                }
                .pickerStyle(.segmented)
                .frame(width: 280)

                TextField("Search logs...", text: $logSearch)
                    .textFieldStyle(.roundedBorder)
                    .font(.caption)
                    .frame(width: 200)

                Spacer()

                Button("Copy") {
                    let dump = filtered.map { "[\($0.timestamp)] [\($0.level.uppercased())] [\($0.category)] \($0.message)" }.joined(separator: "\n")
                    UIPasteboard.general.string = dump
                    store.showToast("Copied \(filtered.count) log lines")
                }
                .font(.caption)

                Button("Clear") {
                    store.bridge.clearLogs()
                    store.refreshLogs()
                }
                .font(.caption)
                .foregroundColor(ZRETheme.accentRed)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .overlay(Rectangle().fill(ZRETheme.border).frame(height: 1), alignment: .bottom)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 3) {
                    ForEach(filtered.reversed()) { e in
                        HStack(alignment: .top, spacing: 8) {
                            Text(e.timestamp)
                                .foregroundColor(ZRETheme.textSecondary)
                            Text("[\(e.level.uppercased())]")
                                .foregroundColor(logColor(e.level))
                                .fontWeight(.semibold)
                            Text("[\(e.category)]")
                                .foregroundColor(ZRETheme.accentCyan)
                            Text(e.message)
                                .foregroundColor(ZRETheme.textPrimary)
                            Spacer()
                        }
                        .font(.system(size: 11, design: .monospaced))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 2)
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    private func logColor(_ level: String) -> Color {
        switch level {
        case "error": return ZRETheme.accentRed
        case "warning": return ZRETheme.accentAmber
        default: return ZRETheme.accentGreen
        }
    }

    // MARK: - Profiler Tab

    private var profilerTab: some View {
        let thermalStr: String = {
            switch ProcessInfo.processInfo.thermalState {
            case .nominal: return "Nominal"
            case .fair: return "Fair"
            case .serious: return "Serious (Lower Preset Advised)"
            case .critical: return "Critical (Throttling)"
            @unknown default: return "Unknown"
            }
        }()

        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 14) {
                statTile("Viewport FPS", value: String(format: "%.1f", store.profiler.fps), accent: ZRETheme.accentGreen)
                statTile("CPU Frame", value: String(format: "%.2f ms", store.profiler.cpuFrameMs), accent: ZRETheme.accentCyan)
                statTile("Draw Calls", value: "\(store.profiler.drawCalls)", accent: ZRETheme.textPrimary)
                statTile("Triangles", value: "\(store.profiler.triangles)", accent: ZRETheme.textPrimary)
                statTile("Entities", value: "\(store.entities.count)", accent: ZRETheme.textPrimary)
                statTile("Metal GPU", value: "\(store.profiler.gpuName) (MSAA \(store.profiler.sampleCount)x)", accent: ZRETheme.accentAmber)
                statTile("Thermal State", value: thermalStr, accent: ZRETheme.accentAmber)
            }
            .padding(14)
        }
    }

    private func statTile(_ title: String, value: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased())
                .font(.caption2.weight(.bold))
                .foregroundColor(ZRETheme.textSecondary)
            Text(value)
                .font(.system(size: 15, weight: .semibold, design: .monospaced))
                .foregroundColor(accent)
        }
        .padding(12)
        .frame(minWidth: 140, alignment: .leading)
        .background(ZRETheme.surfaceElevated)
        .cornerRadius(10)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(ZRETheme.border, lineWidth: 1))
    }

    // MARK: - Build Center, QA Validator & Remote Build Worker

    private var buildCenterTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Button {
                        store.runRuntimeBundleExport()
                    } label: {
                        Label("Export RuntimeBundle + WebExport", systemImage: "shippingbox.and.arrow.backward.fill")
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(ZRETheme.accentRed)
                            .foregroundColor(.white)
                            .cornerRadius(8)
                    }

                    Button {
                        store.runProjectValidation()
                    } label: {
                        Label("Run Project QA Validator", systemImage: "checkmark.shield.fill")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(ZRETheme.accentCyan.opacity(0.22))
                            .foregroundColor(ZRETheme.accentCyan)
                            .cornerRadius(8)
                    }

                    if let qa = store.validationReport, !qa.passed || qa.brokenParentCount > 0 {
                        Button {
                            store.repairProjectReferences()
                        } label: {
                            Label("Repair Broken Refs", systemImage: "wrench.and.screwdriver.fill")
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .background(ZRETheme.accentAmber.opacity(0.22))
                                .foregroundColor(ZRETheme.accentAmber)
                                .cornerRadius(8)
                        }
                    }

                    Button {
                        store.exportDiagnosticBundle()
                    } label: {
                        Label("Export Diagnostics", systemImage: "doc.text.magnifyingglass")
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(ZRETheme.surfaceElevated)
                            .foregroundColor(ZRETheme.textPrimary)
                            .cornerRadius(8)
                    }
                }

                if let qa = store.validationReport {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(qa.passed
                             ? "QA Passed • Entities: \(qa.entityCount) • Assets: \(qa.assetCount) • Warnings: \(qa.warnings.count)"
                             : "QA Failed • Errors: \(qa.errors.count) • Broken Parents: \(qa.brokenParentCount) • Missing Assets: \(qa.missingAssetFileCount)")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(qa.passed ? ZRETheme.accentGreen : ZRETheme.accentRed)
                        ForEach(qa.errors.prefix(4), id: \.self) { err in
                            Text("• Error: \(err)").font(.caption2).foregroundColor(ZRETheme.accentRed)
                        }
                        ForEach(qa.warnings.prefix(3), id: \.self) { warn in
                            Text("• Warning: \(warn)").font(.caption2).foregroundColor(ZRETheme.accentAmber)
                        }
                    }
                    .padding(8)
                    .background(ZRETheme.surfaceElevated)
                    .cornerRadius(8)
                }

                if let rep = store.lastExportReport {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(rep.success
                             ? "RuntimeBundle Exported: \(rep.fileCount) files • Checksum: \(rep.manifestChecksum) • Editor & MCP Excluded"
                             : "Export Error: \(rep.error)")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(rep.success ? ZRETheme.accentGreen : ZRETheme.accentRed)
                        if rep.success {
                            Text("Bundle Path: \(rep.outputDir)")
                                .font(.caption2.monospaced())
                                .foregroundColor(ZRETheme.textSecondary)
                            if let webDir = rep.webExportDir, !webDir.isEmpty {
                                Text("Playable WebExport: \(webDir)")
                                    .font(.caption2.monospaced())
                                    .foregroundColor(ZRETheme.accentCyan)
                            }
                        }
                    }
                    .padding(8)
                    .background(ZRETheme.surfaceElevated)
                    .cornerRadius(8)
                }

                // Remote Build Worker
                VStack(alignment: .leading, spacing: 8) {
                    Text("REMOTE BUILD WORKER (Tools/BuildWorker/server.mjs)")
                        .font(.caption2.weight(.bold))
                        .foregroundColor(ZRETheme.accentCyan)

                    HStack(spacing: 8) {
                        TextField("Worker URL (http://host:8420)", text: $buildWorker.workerURL)
                            .textFieldStyle(.roundedBorder)
                            .font(.caption)
                            .frame(maxWidth: 260)

                        SecureField("Optional Bearer Token", text: $buildWorker.bearerToken)
                            .textFieldStyle(.roundedBorder)
                            .font(.caption)
                            .frame(maxWidth: 180)

                        Button {
                            Task { await buildWorker.probeCapabilities() }
                        } label: {
                            Label(buildWorker.isBusy ? "Working..." : "Probe Worker", systemImage: "network")
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(ZRETheme.accentCyan)
                                .foregroundColor(.black)
                                .cornerRadius(7)
                        }
                        .disabled(buildWorker.isBusy)
                    }

                    Text(buildWorker.statusMessage)
                        .font(.caption2)
                        .foregroundColor(buildWorker.capabilities != nil ? ZRETheme.accentGreen : ZRETheme.textSecondary)

                    if let caps = buildWorker.capabilities, !caps.supportedTargets.isEmpty {
                        HStack(spacing: 8) {
                            ForEach(caps.supportedTargets, id: \.self) { target in
                                Button("Build \(target)") {
                                    Task { await buildWorker.triggerJob(target: target) }
                                }
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(ZRETheme.accentAmber)
                                .foregroundColor(.black)
                                .cornerRadius(7)
                                .disabled(buildWorker.isBusy)
                            }
                        }
                    }

                    if let job = buildWorker.activeJob, !job.logs.isEmpty {
                        Text(job.logs.suffix(6).joined(separator: "\n"))
                            .font(.caption2.monospaced())
                            .foregroundColor(ZRETheme.textSecondary)
                            .padding(6)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(ZRETheme.bgDark)
                            .cornerRadius(6)
                    }
                }
                .padding(10)
                .background(ZRETheme.surfaceElevated.opacity(0.65))
                .cornerRadius(10)

                HStack(spacing: 12) {
                    targetCard("iPadOS / iOS (.ipa)", status: "macOS + Xcode CI Verified", detail: "v0.3.0 Metal renderer + hardware keyboard/gamepad via .github/workflows/zre-ios-ipa.yml.", color: ZRETheme.accentGreen)
                    targetCard("Windows (.exe)", status: "zre_player.exe CI Verified", detail: "Standalone C++20 runtime shell via .github/workflows/zre-windows-player.yml.", color: ZRETheme.accentGreen)
                    targetCard("Web (WebExport)", status: "Playable Export Ready", detail: "Generates index.html + zre_web_player.js (WebGPU probe + Canvas2D runtime) in Builds/WebExport.", color: ZRETheme.accentCyan)
                    targetCard("Android (.apk / .aab)", status: "Requires Android NDK Worker", detail: "RuntimeBundle ready; Gradle + Vulkan Android shell planned cleanly on worker host.", color: ZRETheme.accentAmber)
                }
            }
            .padding(12)
        }
    }

    private func targetCard(_ title: String, status: String, detail: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption.weight(.bold)).foregroundColor(ZRETheme.textPrimary)
            Text(status).font(.caption2.weight(.semibold)).foregroundColor(color)
            Text(detail).font(.caption2).foregroundColor(ZRETheme.textSecondary).fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(ZRETheme.surfaceElevated)
        .cornerRadius(10)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(ZRETheme.border, lineWidth: 1))
    }
}
