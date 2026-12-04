import SwiftUI

struct QuickStartGuideView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                ZRETheme.bgDark.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        guideCard(
                            title: "1. Play Test Controls (No Touch Controls)",
                            icon: "keyboard.fill",
                            color: ZRETheme.accentGreen,
                            lines: [
                                "• Throttle / Brake: W / S or Up / Down Arrow keys (or Gamepad R2 / L2 triggers).",
                                "• Steering: A / D or Left / Right Arrow keys (or Gamepad Left Stick).",
                                "• E-Brake / Drift: Spacebar (or Gamepad A / B).",
                                "• Shortcuts: R = Reset to Track, C = Cycle Camera, P = Photo Mode, Esc = Pause / Exit.",
                                "• Viewport touch controls are disabled during Play Test for an uncluttered cockpit/chase view."
                            ]
                        )

                        guideCard(
                            title: "2. Photo Mode & Replay Scrubber",
                            icon: "camera.aperture",
                            color: ZRETheme.accentCyan,
                            lines: [
                                "• Press Photo Mode (or P) anytime in Play Test to freeze physics and freely orbit, pan, and pinch-zoom around your car.",
                                "• Press Capture PNG to save lossless screenshots directly inside your project's Screenshots/ folder.",
                                "• After driving or finishing a race, launch Replay to scrub timeline frames at 0.25x–2x speed."
                            ]
                        )

                        guideCard(
                            title: "3. Studios, Prefabs & QA Validator",
                            icon: "wrench.and.screwdriver.fill",
                            color: ZRETheme.accentAmber,
                            lines: [
                                "• Use the top studio bar (Scene, Track, World, Race, VFX & Anim, UI Maker, Blocks, AI Bridge) to author a full race without coding.",
                                "• Right-click/long-press an entity or use the Hierarchy Prefabs section to save & stamp reusable props.",
                                "• Open Build Center -> Run Project QA Validator to detect missing assets or broken parents, and Export Diagnostic Bundle."
                            ]
                        )

                        guideCard(
                            title: "4. Standalone Builds & Remote Worker",
                            icon: "shippingbox.and.arrow.backward.fill",
                            color: ZRETheme.accentRed,
                            lines: [
                                "• Export generates both Builds/RuntimeBundle/ (strip-clean editor-free bundle) and Builds/WebExport/ (index.html + Canvas2D/WebGPU-probed web player).",
                                "• Desktop Windows runtime (zre_player.exe) runs standalone C++20 builds via CMake.",
                                "• Optional remote macOS/Windows/Linux builds: run `node Tools/BuildWorker/server.mjs` and connect in Build Center."
                            ]
                        )
                    }
                    .padding(18)
                }
            }
            .navigationTitle("ZRE v0.3.0 Quick-Start Guide")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func guideCard(title: String, icon: String, color: Color, lines: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.bold))
                .foregroundColor(color)
            ForEach(lines, id: \.self) { line in
                Text(line)
                    .font(.caption)
                    .foregroundColor(ZRETheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ZRETheme.panelBg)
        .cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(ZRETheme.border, lineWidth: 1))
    }
}
