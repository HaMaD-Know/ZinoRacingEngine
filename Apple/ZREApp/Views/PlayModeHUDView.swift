import SwiftUI

struct PlayModeHUDView: View {
    @ObservedObject var store: EditorStore

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if !store.isPhotoMode && !store.isReplaying {
                    // Live Authored HUD Widgets
                    if let ui = store.uiScreen {
                        ForEach(ui.widgets.filter(\.visible)) { w in
                            liveWidgetView(w, in: geo.size)
                        }
                    }

                    // Countdown Overlay
                    if let tel = store.telemetry, tel.raceState == "Countdown" {
                        VStack(spacing: 6) {
                            Text("\(max(Int(ceil(tel.countdownSec)), 1))")
                                .font(.system(size: 84, weight: .black, design: .rounded))
                                .foregroundColor(ZRETheme.accentAmber)
                            Text("GET READY • KEYBOARD / GAMEPAD")
                                .font(.headline.weight(.bold))
                                .foregroundColor(.white)
                        }
                        .padding(28)
                        .background(Color.black.opacity(0.65))
                        .cornerRadius(20)
                    }

                    // Race Finish Leaderboard
                    if let tel = store.telemetry, tel.finished {
                        VStack(spacing: 14) {
                            Text("RACE COMPLETE")
                                .font(.title.weight(.black))
                                .foregroundColor(ZRETheme.accentAmber)

                            ForEach(tel.standings) { r in
                                HStack {
                                    Text("#\(r.rank)")
                                        .font(.headline.monospacedDigit())
                                        .foregroundColor(r.isPlayer ? ZRETheme.accentGreen : ZRETheme.textSecondary)
                                        .frame(width: 36, alignment: .leading)
                                    Text(r.name)
                                        .font(.subheadline.weight(r.isPlayer ? .bold : .regular))
                                        .foregroundColor(.white)
                                    Spacer()
                                    Text("Lap \(r.lap)")
                                        .font(.caption.monospacedDigit())
                                        .foregroundColor(ZRETheme.textSecondary)
                                    Text(r.finished ? formatTime(r.finishTimeSec) : String(format: "%.0f km/h", r.speedKmh))
                                        .font(.caption.monospacedDigit())
                                        .foregroundColor(ZRETheme.accentCyan)
                                }
                                .padding(.horizontal, 12)
                            }

                            HStack(spacing: 12) {
                                if store.replayInfo?.available == true {
                                    Button("Watch Replay") { store.startReplay() }
                                        .buttonStyle(.borderedProminent)
                                        .tint(ZRETheme.accentCyan)
                                }
                                Button("Race Again") { store.resetPlayVehicle() }
                                    .buttonStyle(.borderedProminent)
                                    .tint(ZRETheme.accentGreen)
                                Button("Return to Editor") { store.stopPlay() }
                                    .buttonStyle(.bordered)
                                    .tint(.white)
                            }
                            .padding(.top, 6)
                        }
                        .padding(22)
                        .frame(maxWidth: 460)
                        .background(.ultraThinMaterial)
                        .cornerRadius(18)
                        .overlay(RoundedRectangle(cornerRadius: 18).stroke(ZRETheme.border, lineWidth: 1))
                    }
                }

                // Top-right subtle Photo Mode / Replay launcher + Photo/Replay bottom bars (Zero touch driving controls)
                VStack {
                    if !store.isPhotoMode && !store.isReplaying {
                        HStack {
                            Spacer()
                            HStack(spacing: 8) {
                                Button {
                                    store.togglePhotoMode()
                                } label: {
                                    Label("Photo Mode", systemImage: "camera.fill")
                                        .font(.caption2.weight(.semibold))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(Color.black.opacity(0.58))
                                        .foregroundColor(.white)
                                        .cornerRadius(8)
                                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(ZRETheme.border, lineWidth: 1))
                                }

                                if store.replayInfo?.available == true {
                                    Button {
                                        store.startReplay()
                                    } label: {
                                        Label("Replay", systemImage: "clock.arrow.circlepath")
                                            .font(.caption2.weight(.semibold))
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 6)
                                            .background(Color.black.opacity(0.58))
                                            .foregroundColor(ZRETheme.accentCyan)
                                            .cornerRadius(8)
                                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(ZRETheme.border, lineWidth: 1))
                                    }
                                }
                            }
                            .padding(12)
                        }
                    }

                    Spacer()

                    if store.isPhotoMode {
                        photoModeBar
                    } else if store.isReplaying {
                        replayScrubberBar
                    }
                }
            }
        }
    }

    private var photoModeBar: some View {
        HStack(spacing: 14) {
            Image(systemName: "camera.aperture")
                .foregroundColor(ZRETheme.accentAmber)
            Text("PHOTO MODE • Drag to orbit, 2-finger pan, pinch to zoom")
                .font(.caption.weight(.semibold))
                .foregroundColor(.white)
            Spacer()
            Button {
                store.capturePhotoModeScreenshot()
            } label: {
                Label("Capture PNG", systemImage: "photo.badge.plus")
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(ZRETheme.accentGreen)
                    .foregroundColor(.black)
                    .cornerRadius(8)
            }
            Button("Exit Photo Mode") {
                store.togglePhotoMode()
            }
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(ZRETheme.surfaceElevated)
            .foregroundColor(.white)
            .cornerRadius(8)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
        .cornerRadius(14)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(ZRETheme.border, lineWidth: 1))
        .padding(18)
    }

    private var replayScrubberBar: some View {
        let info = store.replayInfo
        let minT = info?.minTimeSec ?? 0
        let maxT = max(info?.maxTimeSec ?? 1, minT + 0.05)
        let curT = min(max(info?.currentTimeSec ?? minT, minT), maxT)
        let spd = info?.speed ?? 1.0

        return VStack(spacing: 8) {
            HStack(spacing: 10) {
                Label("REPLAY", systemImage: "clock.arrow.circlepath")
                    .font(.caption.weight(.bold))
                    .foregroundColor(ZRETheme.accentCyan)

                Slider(
                    value: Binding(
                        get: { curT },
                        set: { store.scrubReplay(timeSec: $0) }
                    ),
                    in: minT...maxT
                )
                .tint(ZRETheme.accentCyan)

                Text(String(format: "%.2fs / %.2fs", curT, maxT))
                    .font(.caption.monospacedDigit())
                    .foregroundColor(.white)
                    .frame(width: 110, alignment: .trailing)
            }

            HStack(spacing: 8) {
                ForEach([Float(0.25), 0.5, 1.0, 2.0], id: \.self) { rate in
                    Button(rate == 1.0 ? "1x" : String(format: "%.2gx", rate)) {
                        store.setReplaySpeed(rate)
                    }
                    .font(.caption2.weight(.bold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(abs(spd - rate) < 0.05 ? ZRETheme.accentCyan : ZRETheme.surfaceElevated)
                    .foregroundColor(abs(spd - rate) < 0.05 ? .black : .white)
                    .cornerRadius(7)
                }

                Spacer()

                Button("Exit Replay") {
                    store.stopReplay()
                }
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(ZRETheme.accentRed)
                .foregroundColor(.white)
                .cornerRadius(8)
            }
        }
        .padding(12)
        .background(.ultraThinMaterial)
        .cornerRadius(14)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(ZRETheme.border, lineWidth: 1))
        .padding(18)
    }

    @ViewBuilder
    private func liveWidgetView(_ w: ZREUIWidgetModel, in size: CGSize) -> some View {
        let px = CGFloat(w.x) * size.width
        let py = CGFloat(w.y) * size.height
        let pw = max(CGFloat(w.width) * size.width, 60)
        let ph = max(CGFloat(w.height) * size.height, 34)
        let tel = store.telemetry

        Group {
            if w.dataBinding == "rpm" {
                let rpmRatio = min(max(Double((tel?.rpm ?? 900) / 8000.0), 0.0), 1.0)
                VStack(alignment: .leading, spacing: 4) {
                    Text("RPM \(Int(tel?.rpm ?? 900))")
                        .font(.caption2.weight(.bold).monospacedDigit())
                        .foregroundColor(.white)
                    GeometryReader { bar in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.15))
                            Capsule()
                                .fill(rpmRatio > 0.85 ? ZRETheme.accentRed : ZRETheme.accentGreen)
                                .frame(width: bar.size.width * rpmRatio)
                        }
                    }
                    .frame(height: 8)
                }
                .padding(8)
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
