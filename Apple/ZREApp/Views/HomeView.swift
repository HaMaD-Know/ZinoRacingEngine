import SwiftUI

struct HomeView: View {
    @ObservedObject var store: EditorStore
    @State private var showNewProject = false
    @State private var selectedTemplate = "Test Track"
    @State private var newProjectName = "ApexGP"
    @State private var showDiagnostics = false
    @State private var searchText = ""

    private var filteredProjects: [ZREProjectSummary] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return store.recentProjects }
        return store.recentProjects.filter { $0.name.lowercased().contains(q) || $0.templateName.lowercased().contains(q) }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ZRETheme.bgDark.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        headerSection
                        templatesSection
                        recentProjectsSection
                    }
                    .padding(24)
                }
            }
            .sheet(isPresented: $showNewProject) {
                newProjectSheet
            }
            .sheet(isPresented: $showDiagnostics) {
                diagnosticsSheet
            }
            .sheet(isPresented: $store.showHelpGuide) {
                QuickStartGuideView()
            }
            .onAppear {
                store.refreshRecentProjects()
            }
        }
    }

    private var headerSection: some View {
        HStack(alignment: .center, spacing: 16) {
            Image("ZRELogo")
                .resizable()
                .scaledToFill()
                .frame(width: 64, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(ZRETheme.border, lineWidth: 1))

            VStack(alignment: .leading, spacing: 4) {
                Text("ZRE — Zino Racing Engine")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(ZRETheme.textPrimary)
                Text("Built for Racing. Designed for Creation.  •  Native iPadOS Metal Engine v0.3.0")
                    .font(.subheadline)
                    .foregroundColor(ZRETheme.textSecondary)
            }

            Spacer()

            Button {
                store.showHelpGuide = true
            } label: {
                Label("Quick Start", systemImage: "questionmark.circle")
                    .font(.subheadline.weight(.medium))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(ZRETheme.surfaceElevated)
                    .foregroundColor(ZRETheme.accentCyan)
                    .cornerRadius(10)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(ZRETheme.border, lineWidth: 1))
            }

            Button {
                showDiagnostics = true
            } label: {
                Label("Device & Storage", systemImage: "cpu")
                    .font(.subheadline.weight(.medium))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(ZRETheme.surfaceElevated)
                    .foregroundColor(ZRETheme.textPrimary)
                    .cornerRadius(10)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(ZRETheme.border, lineWidth: 1))
            }

            Button {
                selectedTemplate = "Test Track"
                newProjectName = "RacingProject\(store.recentProjects.count + 1)"
                showNewProject = true
            } label: {
                Label("New Project", systemImage: "plus")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(ZRETheme.accentRed)
                    .foregroundColor(.white)
                    .cornerRadius(10)
            }
        }
        .padding(18)
        .background(ZRETheme.panelBg)
        .cornerRadius(16)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(ZRETheme.border, lineWidth: 1))
    }

    private var templatesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("RACING TEMPLATES")
                .font(.caption.weight(.bold))
                .tracking(1.1)
                .foregroundColor(ZRETheme.textSecondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(ProjectManager.templates, id: \.name) { tmpl in
                        Button {
                            selectedTemplate = tmpl.name
                            newProjectName = tmpl.name.replacingOccurrences(of: " ", with: "") + "Game"
                            showNewProject = true
                        } label: {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Image(systemName: tmpl.icon)
                                        .font(.title2)
                                        .foregroundColor(ZRETheme.accentRed)
                                    Spacer()
                                    Text("Cinematic")
                                        .font(.caption2.weight(.semibold))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(ZRETheme.accentAmber.opacity(0.16))
                                        .foregroundColor(ZRETheme.accentAmber)
                                        .cornerRadius(6)
                                }
                                Text(tmpl.name)
                                    .font(.headline)
                                    .foregroundColor(ZRETheme.textPrimary)
                                Text(tmpl.subtitle)
                                    .font(.caption)
                                    .foregroundColor(ZRETheme.textSecondary)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                            }
                            .padding(14)
                            .frame(width: 230, height: 130, alignment: .topLeading)
                            .background(ZRETheme.panelBg)
                            .cornerRadius(14)
                            .overlay(RoundedRectangle(cornerRadius: 14).stroke(ZRETheme.border, lineWidth: 1))
                        }
                    }
                }
            }
        }
    }

    private var recentProjectsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("RECENT PROJECTS (.zreproj)")
                    .font(.caption.weight(.bold))
                    .tracking(1.1)
                    .foregroundColor(ZRETheme.textSecondary)
                Spacer()
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(ZRETheme.textSecondary)
                    TextField("Filter projects...", text: $searchText)
                        .textFieldStyle(.plain)
                        .frame(width: 200)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(ZRETheme.panelBg)
                .cornerRadius(8)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(ZRETheme.border, lineWidth: 1))
            }

            if filteredProjects.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "folder.badge.plus")
                        .font(.system(size: 38))
                        .foregroundColor(ZRETheme.textSecondary)
                    Text("No ZRE projects yet")
                        .font(.headline)
                        .foregroundColor(ZRETheme.textPrimary)
                    Text("Create a project from a racing template above. Projects are saved in Files › On My iPad › ZRE › ZREProjects.")
                        .font(.subheadline)
                        .foregroundColor(ZRETheme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(40)
                .background(ZRETheme.panelBg)
                .cornerRadius(14)
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(ZRETheme.border, lineWidth: 1))
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 290), spacing: 14)], spacing: 14) {
                    ForEach(filteredProjects) { proj in
                        projectCard(proj)
                    }
                }
            }
        }
    }

    private func projectCard(_ proj: ZREProjectSummary) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "car.fill")
                    .foregroundColor(ZRETheme.accentCyan)
                Text(proj.name)
                    .font(.headline)
                    .foregroundColor(ZRETheme.textPrimary)
                    .lineLimit(1)
                Spacer()
                if proj.hasRecovery {
                    Text("Recovery")
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(ZRETheme.accentAmber.opacity(0.25))
                        .foregroundColor(ZRETheme.accentAmber)
                        .cornerRadius(4)
                }
                Menu {
                    Button("Open Project") { store.openProject(at: proj.path) }
                    Button("Duplicate") {
                        _ = ProjectManager.duplicateProject(at: proj.path)
                        store.refreshRecentProjects()
                    }
                    Divider()
                    Button("Delete", role: .destructive) {
                        _ = ProjectManager.deleteProject(at: proj.path)
                        store.refreshRecentProjects()
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.title3)
                        .foregroundColor(ZRETheme.textSecondary)
                        .frame(width: 34, height: 34)
                }
            }

            HStack(spacing: 12) {
                Label(proj.templateName, systemImage: "road.lanes")
                Label(proj.graphicsPreset, systemImage: "sparkles")
            }
            .font(.caption)
            .foregroundColor(ZRETheme.textSecondary)

            HStack {
                Text(ProjectManager.formatBytes(proj.sizeBytes))
                Text("•")
                Text(proj.modifiedAt, style: .relative)
                Spacer()
                Button("Open") {
                    store.openProject(at: proj.path)
                }
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(ZRETheme.accentRed)
                .foregroundColor(.white)
                .cornerRadius(7)
            }
            .font(.caption2)
            .foregroundColor(ZRETheme.textSecondary)
        }
        .padding(14)
        .background(ZRETheme.panelBg)
        .cornerRadius(14)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(ZRETheme.border, lineWidth: 1))
        .onTapGesture {
            store.openProject(at: proj.path)
        }
    }

    private var newProjectSheet: some View {
        NavigationStack {
            Form {
                Section("Project Details") {
                    TextField("Project Name", text: $newProjectName)
                    Picker("Template", selection: $selectedTemplate) {
                        ForEach(ProjectManager.templates, id: \.name) { t in
                            Text(t.name).tag(t.name)
                        }
                    }
                }
                Section("Defaults") {
                    LabeledContent("Graphics Preset", value: "Cinematic (Source Quality Preserved)")
                    LabeledContent("Format", value: ".zreproj v1")
                }
            }
            .navigationTitle("Create ZRE Project")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showNewProject = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        showNewProject = false
                        store.createAndOpenProject(name: newProjectName, templateName: selectedTemplate)
                    }
                    .disabled(newProjectName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private var diagnosticsSheet: some View {
        NavigationStack {
            List {
                Section("Metal & Hardware Capabilities") {
                    ForEach(ProjectManager.deviceDiagnostics(), id: \.0) { row in
                        LabeledContent(row.0, value: row.1)
                    }
                }
                Section("Storage") {
                    LabeledContent("Projects Directory", value: ProjectManager.projectsRootURL.lastPathComponent)
                    LabeledContent("Project Count", value: "\(store.recentProjects.count)")
                    let total = store.recentProjects.reduce(UInt64(0)) { $0 + $1.sizeBytes }
                    LabeledContent("Total Projects Size", value: ProjectManager.formatBytes(total))
                }
            }
            .navigationTitle("Device & Storage")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showDiagnostics = false }
                }
            }
        }
    }
}
