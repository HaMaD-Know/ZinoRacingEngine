import SwiftUI

struct PlayModeHUDView: View {
    @ObservedObject var store: EditorStore

    var body: some View {
        let tel = store.telemetry

        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                // Authored UI Maker HUD Widgets
                if let screen = store.uiScreen {
                    ForEach(screen.widgets) { w in
                        if w.visible {
                            liveWidgetView(w, tel: tel, canvasSize: geo.size)
                        }
                    }
                }

                // Countdown Overlay
                if let tel, tel.raceState == "Countdown", tel.countdownSec > 0.05 {
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            Text("\(Int(ceil(tel.countdownSec)))")
                                .font(.system(size: 86, weight: .black, design: .rounded))
                                .foregroundColor(ZRETheme.accentAmber)
                                .shadow(color: .black, radius: 10)
                            Spacer()
                        }
                        Spacer()
                    }
                    .allowsHitTesting(false)
                }

                // Race Finished Leaderboard Overlay
                if let tel, tel.finished {
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            VStack(spacing: 12) {
                                Text("RACE FINISHED!")
                                    .font(.title.weight(.black))
                                    .foregroundColor(ZRETheme.accentAmber)
                                Text("Final Time: \(formatTime(tel.raceClockSec))")
                                    .font(.headline.monospacedDigit())
                                    .foregroundColor(.white)

                                ForEach(tel.standings) { st in
                                    HStack {
                                        Text("#\(st.rank)").fontWeight(.bold).foregroundColor(ZRETheme.accentCyan)
                                        Text(st.name).foregroundColor(st.isPlayer ? ZRETheme.accentAmber : .white)
                                        Spacer()
                                        Text(st.finished ? formatTime(st.finishTimeSec) : "Lap \(st.lap)")
                                            .font(.caption.monospacedDigit())
                                            .foregroundColor(ZRETheme.textSecondary)
                                    }
                                    .frame(width: 280)
                                }

                                Button("Return to Editor") { store.stopPlay() }
                                    .font(.subheadline.weight(.bold))
                                    .padding(.horizontal, 20)
                                    .padding(.vertical, 9)
                                    .background(ZRETheme.accentRed)
                                    .foregroundColor(.white)
                                    .cornerRadius(9)
                            }
                            .padding(24)
                            .background(.ultraThinMaterial)
                            .cornerRadius(18)
                            .overlay(RoundedRectangle(cornerRadius: 18).stroke(ZRETheme.border, lineWidth: 1))
                            Spacer()
                        }
                        Spacer()
                    }
                }

                // Bottom Multi-Touch Controls
                VStack {
                    Spacer()
                    HStack(alignment: .bottom) {
                        HStack(spacing: 12) {
                            HoldButtonView(icon: "arrow.left", label: "LEFT", tint: .white) { active in
                                store.steerInput = active ? -1.0 : 0.0
                            }
                            HoldButtonView(icon: "arrow.right", label: "RIGHT", tint: .white) { active in
                                store.steerInput = active ? 1.0 : 0.0
                            }
                        }

                        Spacer()

                        HStack(spacing: 12) {
                            HoldButtonView(icon: "exclamationmark.octagon.fill", label: "E-BRAKE", tint: ZRETheme.accentAmber) { active in
                                store.handbrakeInput = active
                            }
                            HoldButtonView(icon: "minus.circle.fill", label: "BRAKE", tint: ZRETheme.accentRed) { active in
                                store.brakeInput = active ? 1.0 : 0.0
                            }
                            HoldButtonView(icon: "arrow.up.circle.fill", label: "GAS", tint: ZRETheme.accentGreen) { active in
                                store.throttleInput = active ? 1.0 : 0.0
                            }
                        }
                    }
                    .padding(18)
                }
            }
        }
    }

    @ViewBuilder
    private func liveWidgetView(_ w: ZREUIWidgetModel, tel: ZREVehicleTelemetryModel?, canvasSize: CGSize) -> some View {
        let px = CGFloat(w.x) * canvasSize.width
        let py = CGFloat(w.y) * canvasSize.height
        let pw = CGFloat(w.width) * canvasSize.width
        let ph = CGFloat(w.height) * canvasSize.height

        Group {
            if w.type == "Button" {
                Button {
                    switch w.actionBinding {
                    case "toggleCamera": store.cyclePlayCamera()
                    case "resetCar": store.resetPlayVehicle()
                    case "pauseRace": store.togglePausePlay()
                    default: break
                    }
                } label: {
                    Text(w.text.isEmpty ? w.name : w.text)
                        .font(.system(size: CGFloat(w.fontSize), weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: pw, height: ph)
                        .background(.ultraThinMaterial)
                        .cornerRadius(10)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(ZRETheme.border, lineWidth: 1))
                }
            } else if w.dataBinding == "rpm" || w.type == "Tachometer" {
                let frac = min(max(Double(((tel?.rpm ?? 950) - 950) / 6850.0), 0.0), 1.0)
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(Int((tel?.rpm ?? 950).rounded())) RPM")
                        .font(.caption2.weight(.bold).monospacedDigit())
                        .foregroundColor(.white)
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(0.15))
                            RoundedRectangle(cornerRadius: 4)
                                .fill(frac > 0.82 ? ZRETheme.accentRed : ZRETheme.accentCyan)
                                .frame(width: g.size.width * frac)
                        }
                    }
                }
                .padding(7)
                .frame(width: pw, height: ph)
                .background(.ultraThinMaterial)
                .cornerRadius(10)
            } else if w.dataBinding == "minimap" || w.type == "Minimap" {
                minimapView(size: CGSize(width: pw, height: ph))
            } else {
                Text(boundText(for: w, tel: tel))
                    .font(.system(size: CGFloat(w.fontSize), weight: .heavy, design: .monospaced))
                    .foregroundColor(.white)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .padding(.horizontal, 8)
                    .frame(width: pw, height: ph)
                    .background(.ultraThinMaterial)
                    .cornerRadius(10)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(ZRETheme.border, lineWidth: 1))
            }
        }
        .position(x: px + pw * 0.5, y: py + ph * 0.5)
    }

    private func minimapView(size: CGSize) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.65))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(ZRETheme.border, lineWidth: 1))
            if let dbg = store.trackDebug, !dbg.racingLine.isEmpty {
                Canvas { ctx, sz in
                    let pts = dbg.racingLine.compactMap { $0.count == 3 ? CGPoint(x: Double($0[0]), y: Double($0[2])) : nil }
                    guard let minX = pts.map(\.x).min(), let maxX = pts.map(\.x).max(),
                          let minY = pts.map(\.y).min(), let maxY = pts.map(\.y).max() else { return }
                    let span = max(max(maxX - minX, maxY - minY), 10.0)
                    let pad = 12.0
                    let scale = min(sz.width - pad * 2, sz.height - pad * 2) / span
                    func toMap(_ p: CGPoint) -> CGPoint {
                        CGPoint(x: pad + (p.x - minX) * scale, y: pad + (p.y - minY) * scale)
                    }
                    var path = Path()
                    for (i, pt) in pts.enumerated() {
                        let mp = toMap(pt)
                        if i == 0 { path.move(to: mp) } else { path.addLine(to: mp) }
                    }
                    if dbg.closedLoop { path.closeSubpath() }
                    ctx.stroke(path, with: .color(.white.opacity(0.6)), lineWidth: 3)

                    // Draw player & AI dots
                    for ent in store.entities where ent.vehicle != nil {
                        let mp = toMap(CGPoint(x: Double(ent.transform.position[0]), y: Double(ent.transform.position[2])))
                        let isPlayer = (ent.id == store.telemetry?.vehicleEntityId)
                        let rect = CGRect(x: mp.x - 4, y: mp.y - 4, width: 8, height: 8)
                        ctx.fill(Path(ellipseIn: rect), with: .color(isPlayer ? ZRETheme.accentRed : ZRETheme.accentAmber))
                    }
                }
            }
        }
        .frame(width: size.width, height: size.height)
    }

    private func boundText(for w: ZREUIWidgetModel, tel: ZREVehicleTelemetryModel?) -> String {
        switch w.dataBinding {
        case "speedKmh":
            return "\(Int((tel?.speedKmh ?? 0).rounded())) KM/H"
        case "gear":
            let g = tel?.gear ?? 1
            return g == 0 ? "R" : "\(g)"
        case "lapTime":
            let lap = tel?.currentLap ?? 1
            let tot = tel?.totalLaps ?? 3
            return "L\(lap)/\(tot) \(formatTime(tel?.raceClockSec ?? 0))"
        case "position":
            return "POS \(tel?.position ?? 1)/\(max(tel?.totalRacers ?? 1, 1))"
        case "driftScore":
            return "DRIFT \(Int((tel?.driftScore ?? 0).rounded()))"
        default:
            return w.text
        }
    }

    private func formatTime(_ sec: Float) -> String {
        let s = max(sec, 0)
        let mins = Int(s) / 60
        let rem = s - Float(mins * 60)
        return String(format: "%02d:%05.2f", mins, rem)
    }
}

private struct HoldButtonView: View {
    let icon: String
    let label: String
    let tint: Color
    let onState: (Bool) -> Void

    @State private var isPressed = false

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.title2.weight(.bold))
            Text(label)
                .font(.caption2.weight(.bold))
        }
        .foregroundColor(isPressed ? .black : tint)
        .frame(width: 78, height: 70)
        .background(isPressed ? tint : Color.black.opacity(0.55))
        .cornerRadius(14)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(tint.opacity(0.7), lineWidth: 1.5))
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !isPressed {
                        isPressed = true
                        onState(true)
                    }
                }
                .onEnded { _ in
                    isPressed = false
                    onState(false)
                }
        )
    }
}
