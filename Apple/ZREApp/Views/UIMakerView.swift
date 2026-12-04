import SwiftUI

struct UIMakerView: View {
    @ObservedObject var store: EditorStore
    @State private var selectedWidgetId: String?
    @State private var deviceFrame: String = "iPad Landscape (4:3)"
    @State private var showSafeArea: Bool = true
    @State private var dragStartNorm: CGPoint?

    private var aspectRatio: CGFloat {
        switch deviceFrame {
        case "iPhone Landscape (19.5:9)": return 19.5 / 9.0
        case "16:9 Desktop": return 16.0 / 9.0
        default: return 4.0 / 3.0
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            // Left Toolbox & Templates
            VStack(alignment: .leading, spacing: 10) {
                Text("UI MAKER")
                    .font(.caption.weight(.bold))
                    .foregroundColor(ZRETheme.accentRed)

                Text("HUD TEMPLATES")
                    .font(.caption2.weight(.bold))
                    .foregroundColor(ZRETheme.textSecondary)
                ForEach(["Modern GT HUD", "Minimalist Sim HUD", "Drift HUD", "Drag Strip HUD"], id: \.self) { t in
                    Button(t) {
                        selectedWidgetId = nil
                        store.loadUITemplate(t)
                    }
                    .font(.caption2.weight(.semibold))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(store.uiScreen?.templateName == t ? ZRETheme.accentRed : ZRETheme.surfaceElevated)
                    .foregroundColor(.white)
                    .cornerRadius(7)
                }

                Divider()
                Text("ADD WIDGET")
                    .font(.caption2.weight(.bold))
                    .foregroundColor(ZRETheme.textSecondary)
                ForEach([
                    ("Speedometer", "speedKmh", "0 KM/H"),
                    ("GearIndicator", "gear", "1"),
                    ("Tachometer", "rpm", "RPM"),
                    ("LapTimer", "lapTime", "LAP 1/3"),
                    ("PositionBadge", "position", "POS 1/4"),
                    ("DriftScore", "driftScore", "DRIFT 0"),
                    ("Minimap", "minimap", "MAP"),
                    ("Text", "", "RACE TITLE"),
                    ("Button", "", "ACTION")
                ], id: \.0) { item in
                    Button {
                        addWidget(type: item.0, binding: item.1, text: item.2)
                    } label: {
                        Label(item.0, systemImage: "plus.square")
                            .font(.caption2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 5)
                    }
                }
                Spacer()
            }
            .padding(12)
            .frame(width: 215)
            .background(ZRETheme.panelBg)
            .overlay(Rectangle().fill(ZRETheme.border).frame(width: 1), alignment: .trailing)

            // Center Interactive Canvas
            VStack(spacing: 8) {
                HStack(spacing: 12) {
                    Picker("Frame", selection: $deviceFrame) {
                        Text("iPad Landscape (4:3)").tag("iPad Landscape (4:3)")
                        Text("iPhone Landscape (19.5:9)").tag("iPhone Landscape (19.5:9)")
                        Text("16:9 Desktop").tag("16:9 Desktop")
                    }
                    .pickerStyle(.menu)

                    Toggle("Safe Area", isOn: $showSafeArea)
                        .font(.caption)
                        .fixedSize()

                    Spacer()
                    Text("Drag widgets directly on canvas — exported live to Play Mode HUD")
                        .font(.caption2)
                        .foregroundColor(ZRETheme.textSecondary)
                }
                .padding(.horizontal, 14)
                .padding(.top, 10)

                GeometryReader { geo in
                    let maxW = geo.size.width - 32
                    let maxH = geo.size.height - 24
                    let canvasW = min(maxW, maxH * aspectRatio)
                    let canvasH = canvasW / aspectRatio

                    ZStack(alignment: .topLeading) {
                        // Simulated track background inside UI canvas
                        RoundedRectangle(cornerRadius: 12)
                            .fill(LinearGradient(colors: [Color(red: 0.11, green: 0.14, blue: 0.20), Color(red: 0.07, green: 0.08, blue: 0.10)], startPoint: .top, endPoint: .bottom))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.25), lineWidth: 1.5))

                        if showSafeArea {
                            RoundedRectangle(cornerRadius: 8)
                                .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [5, 5]))
                                .foregroundColor(ZRETheme.accentCyan.opacity(0.45))
                                .padding(14)
                        }

                        if let screen = store.uiScreen {
                            ForEach(screen.widgets) { w in
                                if w.visible {
                                    widgetPreview(w, canvasSize: CGSize(width: canvasW, height: canvasH), screen: screen)
                                }
                            }
                        }
                    }
                    .frame(width: canvasW, height: canvasH)
                    .position(x: geo.size.width * 0.5, y: geo.size.height * 0.5)
                }
            }
            .background(ZRETheme.bgDark)

            // Right Widget Inspector
            VStack(alignment: .leading, spacing: 10) {
                Text("WIDGET PROPERTIES")
                    .font(.caption.weight(.bold))
                    .foregroundColor(ZRETheme.accentCyan)

                if let screen = store.uiScreen,
                   let idx = screen.widgets.firstIndex(where: { $0.id == selectedWidgetId }) {
                    let w = screen.widgets[idx]
                    TextField("Name", text: Binding(
                        get: { w.name },
                        set: { v in
                            var s = screen; s.widgets[idx].name = v; store.commitUIScreen(s)
                        }
                    ))
                    .textFieldStyle(.roundedBorder)
                    .font(.caption)

                    TextField("Label Text", text: Binding(
                        get: { w.text },
                        set: { v in
                            var s = screen; s.widgets[idx].text = v; store.commitUIScreen(s)
                        }
                    ))
                    .textFieldStyle(.roundedBorder)
                    .font(.caption)

                    Picker("Data Binding", selection: Binding(
                        get: { w.dataBinding },
                        set: { v in
                            var s = screen; s.widgets[idx].dataBinding = v; store.commitUIScreen(s)
                        }
                    )) {
                        ForEach(["", "speedKmh", "rpm", "gear", "lapTime", "position", "driftScore", "minimap"], id: \.self) {
                            Text($0.isEmpty ? "None" : $0).tag($0)
                        }
                    }
                    .font(.caption)

                    Picker("Button Action", selection: Binding(
                        get: { w.actionBinding },
                        set: { v in
                            var s = screen; s.widgets[idx].actionBinding = v; store.commitUIScreen(s)
                        }
                    )) {
                        ForEach(["none", "toggleCamera", "resetCar", "pauseRace"], id: \.self) {
                            Text($0).tag($0)
                        }
                    }
                    .font(.caption)

                    HStack {
                        Text("Width: \(Int(w.width * 100))%").font(.caption2)
                        Slider(value: Binding(
                            get: { w.width },
                            set: { v in var s = screen; s.widgets[idx].width = v; store.commitUIScreen(s) }
                        ), in: 0.05...0.60)
                    }
                    HStack {
                        Text("Height: \(Int(w.height * 100))%").font(.caption2)
                        Slider(value: Binding(
                            get: { w.height },
                            set: { v in var s = screen; s.widgets[idx].height = v; store.commitUIScreen(s) }
                        ), in: 0.04...0.35)
                    }
                    HStack {
                        Text("Font: \(Int(w.fontSize))pt").font(.caption2)
                        Slider(value: Binding(
                            get: { w.fontSize },
                            set: { v in var s = screen; s.widgets[idx].fontSize = v; store.commitUIScreen(s) }
                        ), in: 10...36)
                    }

                    Button("Delete Widget", role: .destructive) {
                        var s = screen
                        s.widgets.remove(at: idx)
                        selectedWidgetId = nil
                        store.commitUIScreen(s)
                    }
                    .font(.caption.weight(.semibold))
                } else {
                    Text("Tap a widget on the HUD canvas to inspect or drag it.")
                        .font(.caption)
                        .foregroundColor(ZRETheme.textSecondary)
                }
                Spacer()
            }
            .padding(12)
            .frame(width: 255)
            .background(ZRETheme.panelBg)
            .overlay(Rectangle().fill(ZRETheme.border).frame(width: 1), alignment: .leading)
        }
    }

    private func addWidget(type: String, binding: String, text: String) {
        guard var screen = store.uiScreen else { return }
        let id = "w_\(Int(Date().timeIntervalSince1970 * 1000) % 100000)"
        let nw = ZREUIWidgetModel(
            id: id, name: type, type: type,
            x: 0.40, y: 0.42, width: 0.18, height: 0.10,
            text: text, colorHex: "#FFFFFF", bgColorHex: "#141821D8",
            fontSize: 16, visible: true, dataBinding: binding,
            actionBinding: type == "Button" ? "toggleCamera" : "none"
        )
        screen.widgets.append(nw)
        selectedWidgetId = id
        store.commitUIScreen(screen)
    }

    private func widgetPreview(_ w: ZREUIWidgetModel, canvasSize: CGSize, screen: ZREUIScreenModel) -> some View {
        let isSelected = selectedWidgetId == w.id
        let px = CGFloat(w.x) * canvasSize.width
        let py = CGFloat(w.y) * canvasSize.height
        let pw = CGFloat(w.width) * canvasSize.width
        let ph = CGFloat(w.height) * canvasSize.height

        return ZStack {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.black.opacity(0.65))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(isSelected ? ZRETheme.accentAmber : Color.white.opacity(0.25), lineWidth: isSelected ? 2 : 1))
            Text(w.text.isEmpty ? w.name : w.text)
                .font(.system(size: max(10, CGFloat(w.fontSize) * 0.68), weight: .bold, design: .monospaced))
                .foregroundColor(.white)
                .lineLimit(1)
        }
        .frame(width: pw, height: ph)
        .position(x: px + pw * 0.5, y: py + ph * 0.5)
        .onTapGesture {
            selectedWidgetId = w.id
        }
        .gesture(
            DragGesture()
                .onChanged { val in
                    selectedWidgetId = w.id
                    guard let idx = screen.widgets.firstIndex(where: { $0.id == w.id }) else { return }
                    if dragStartNorm == nil {
                        dragStartNorm = CGPoint(x: CGFloat(w.x), y: CGFloat(w.y))
                    }
                    let base = dragStartNorm!
                    let nx = min(max(Float(base.x + val.translation.width / max(canvasSize.width, 1)), 0.0), 1.0 - w.width)
                    let ny = min(max(Float(base.y + val.translation.height / max(canvasSize.height, 1)), 0.0), 1.0 - w.height)
                    var updated = screen
                    updated.widgets[idx].x = nx
                    updated.widgets[idx].y = ny
                    store.uiScreen = updated
                }
                .onEnded { _ in
                    dragStartNorm = nil
                    if let current = store.uiScreen {
                        store.commitUIScreen(current)
                    }
                }
        )
    }
}
