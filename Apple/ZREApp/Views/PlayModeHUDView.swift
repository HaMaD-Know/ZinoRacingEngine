import SwiftUI

struct PlayModeHUDView: View {
    @ObservedObject var store: EditorStore

    var body: some View {
        let tel = store.telemetry
        let kmh = Int((tel?.speedKmh ?? 0).rounded())
        let rpm = Int((tel?.rpm ?? 900).rounded())
        let gearText: String = {
            guard let g = tel?.gear else { return "N" }
            return g == 0 ? "R" : "\(g)"
        }()
        let rpmFraction = min(max(Double((tel?.rpm ?? 900) - 900) / 6850.0, 0.0), 1.0)

        VStack {
            // Top Telemetry Cluster
            HStack {
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(kmh)")
                            .font(.system(size: 32, weight: .black, design: .monospaced))
                            .foregroundColor(.white)
                        Text("KM/H")
                            .font(.caption2.weight(.bold))
                            .foregroundColor(ZRETheme.textSecondary)
                    }

                    VStack(alignment: .center, spacing: 2) {
                        Text(gearText)
                            .font(.system(size: 28, weight: .heavy, design: .monospaced))
                            .foregroundColor(ZRETheme.accentAmber)
                        Text("GEAR")
                            .font(.caption2.weight(.bold))
                            .foregroundColor(ZRETheme.textSecondary)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(rpm) RPM")
                            .font(.caption.weight(.bold).monospacedDigit())
                            .foregroundColor(ZRETheme.textPrimary)
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(0.14))
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(rpmFraction > 0.82 ? ZRETheme.accentRed : ZRETheme.accentCyan)
                                    .frame(width: geo.size.width * rpmFraction)
                            }
                        }
                        .frame(width: 120, height: 8)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.ultraThinMaterial)
                .cornerRadius(14)
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(ZRETheme.border, lineWidth: 1))

                Spacer()

                Button {
                    store.resetPlayVehicle()
                } label: {
                    Label("Reset Car", systemImage: "arrow.counterclockwise")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(.ultraThinMaterial)
                        .foregroundColor(.white)
                        .cornerRadius(10)
                }
            }
            .padding(14)

            Spacer()

            // Bottom Touch Controls for iPad
            HStack(alignment: .bottom) {
                // Steering Left / Right
                HStack(spacing: 12) {
                    holdPad(icon: "arrow.left", label: "LEFT") { active in
                        store.steerInput = active ? -1.0 : 0.0
                    }
                    holdPad(icon: "arrow.right", label: "RIGHT") { active in
                        store.steerInput = active ? 1.0 : 0.0
                    }
                }

                Spacer()

                // Handbrake, Brake, Throttle
                HStack(spacing: 12) {
                    holdPad(icon: "exclamationmark.octagon.fill", label: "E-BRAKE", tint: ZRETheme.accentAmber) { active in
                        store.handbrakeInput = active
                    }
                    holdPad(icon: "minus.circle.fill", label: "BRAKE", tint: ZRETheme.accentRed) { active in
                        store.brakeInput = active ? 1.0 : 0.0
                    }
                    holdPad(icon: "arrow.up.circle.fill", label: "GAS", tint: ZRETheme.accentGreen) { active in
                        store.throttleInput = active ? 1.0 : 0.0
                    }
                }
            }
            .padding(18)
        }
    }

    private func holdPad(icon: String, label: String, tint: Color = .white, onState: @escaping (Bool) -> Void) -> some View {
        HoldButtonView(icon: icon, label: label, tint: tint, onState: onState)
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
