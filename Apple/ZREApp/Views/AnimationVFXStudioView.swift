import SwiftUI

struct AnimationVFXStudioView: View {
    @ObservedObject var store: EditorStore
    @State private var scrubTimeSec: Float = 0.0
    @State private var selectedEasing: String = "easeInOut"

    private let particlePresets = ["Tire Smoke", "Exhaust Flame", "Sparks", "Dust", "Rain", "Confetti"]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Label("VFX & ANIMATION STUDIO", systemImage: "sparkles")
                    .font(.caption.weight(.bold))
                    .tracking(0.9)
                    .foregroundColor(ZRETheme.accentAmber)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(ZRETheme.panelHeader)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    animationSection
                    particlesSection
                }
                .padding(12)
            }
        }
        .background(ZRETheme.panelBg)
        .overlay(Rectangle().fill(ZRETheme.border).frame(width: 1), alignment: .leading)
        .onAppear {
            store.loadAnimationAndParticles()
        }
    }

    private var animationSection: some View {
        let clip = store.animationClip
        let maxDuration = max(clip?.durationSec ?? 4.0, 0.5)

        return VStack(alignment: .leading, spacing: 8) {
            Text("KEYFRAME ANIMATION TIMELINE")
                .font(.caption2.weight(.bold))
                .foregroundColor(ZRETheme.accentCyan)

            if let clip {
                HStack {
                    Text("Duration: \(String(format: "%.1fs", clip.durationSec))")
                        .font(.caption2)
                        .foregroundColor(ZRETheme.textSecondary)
                    Spacer()
                    Toggle("Loop", isOn: Binding(
                        get: { clip.loop },
                        set: { val in
                            var updated = clip
                            updated.loop = val
                            if store.bridge.setAnimationClip(updated) {
                                store.animationClip = updated
                                store.isDirty = store.bridge.isDirty
                            }
                        }
                    ))
                    .font(.caption2)
                    .labelsHidden()
                    Text("Loop")
                        .font(.caption2)
                        .foregroundColor(ZRETheme.textSecondary)
                }

                HStack(spacing: 8) {
                    Text(String(format: "%.2fs", scrubTimeSec))
                        .font(.caption2.monospacedDigit())
                        .foregroundColor(ZRETheme.textPrimary)
                        .frame(width: 44, alignment: .leading)
                    Slider(value: Binding(
                        get: { scrubTimeSec },
                        set: { v in
                            scrubTimeSec = v
                            store.scrubAnimation(timeSec: v)
                        }
                    ), in: 0...maxDuration)
                    .tint(ZRETheme.accentCyan)
                }

                HStack(spacing: 8) {
                    Picker("Easing", selection: $selectedEasing) {
                        Text("EaseInOut").tag("easeInOut")
                        Text("Linear").tag("linear")
                        Text("Step").tag("step")
                    }
                    .pickerStyle(.menu)

                    Spacer()

                    Button {
                        store.addKeyframeForSelected(timeSec: scrubTimeSec, easing: selectedEasing)
                    } label: {
                        Label("Key Selected", systemImage: "diamond.fill")
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(ZRETheme.accentAmber.opacity(0.24))
                            .foregroundColor(ZRETheme.accentAmber)
                            .cornerRadius(7)
                    }
                    .disabled(store.selectedEntityId == nil)
                }

                if clip.tracks.isEmpty {
                    Text("Select any prop/entity, move it in the 3D viewport, then press Key Selected at different timestamps.")
                        .font(.caption2)
                        .foregroundColor(ZRETheme.textSecondary)
                } else {
                    ForEach(clip.tracks) { tr in
                        HStack {
                            Text(tr.targetName)
                                .font(.caption2.weight(.semibold))
                                .foregroundColor(ZRETheme.textPrimary)
                            Spacer()
                            Text("\(tr.keyframes.count) key(s)")
                                .font(.caption2.monospacedDigit())
                                .foregroundColor(ZRETheme.accentCyan)
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
        }
        .padding(10)
        .background(ZRETheme.surfaceElevated.opacity(0.6))
        .cornerRadius(10)
    }

    private var particlesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("GPU BILLBOARD PARTICLES & VFX")
                .font(.caption2.weight(.bold))
                .foregroundColor(ZRETheme.accentCyan)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                ForEach(particlePresets, id: \.self) { preset in
                    let active = store.particleConfig?.preset == preset
                    Button {
                        store.loadParticlePreset(preset)
                        store.triggerParticleBurst()
                    } label: {
                        Text(preset)
                            .font(.caption2.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(active ? ZRETheme.accentRed : ZRETheme.bgDark)
                            .foregroundColor(active ? .white : ZRETheme.textSecondary)
                            .cornerRadius(7)
                    }
                }
            }

            if let cfg = store.particleConfig {
                Toggle("Enabled in Play Mode", isOn: Binding(
                    get: { cfg.enabled },
                    set: { v in
                        var u = cfg; u.enabled = v
                        if store.bridge.setParticleConfig(u) { store.particleConfig = u }
                    }
                ))
                .font(.caption)

                sliderRow("Emit Rate", value: cfg.emitRate, range: 1...250, unit: "/s") { v in
                    var u = cfg; u.emitRate = v
                    if store.bridge.setParticleConfig(u) { store.particleConfig = u }
                }
                sliderRow("Lifetime", value: cfg.lifetimeSec, range: 0.1...4.0, unit: "s") { v in
                    var u = cfg; u.lifetimeSec = v
                    if store.bridge.setParticleConfig(u) { store.particleConfig = u }
                }
                sliderRow("Start Size", value: cfg.startSize, range: 0.05...2.5, unit: "m") { v in
                    var u = cfg; u.startSize = v
                    if store.bridge.setParticleConfig(u) { store.particleConfig = u }
                }
                sliderRow("Spread", value: cfg.spread, range: 0...15.0, unit: "") { v in
                    var u = cfg; u.spread = v
                    if store.bridge.setParticleConfig(u) { store.particleConfig = u }
                }

                Button {
                    store.triggerParticleBurst()
                } label: {
                    Label("Preview Burst in Viewport", systemImage: "burst.fill")
                        .font(.caption.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(ZRETheme.accentGreen)
                        .foregroundColor(.black)
                        .cornerRadius(8)
                }
            }
        }
        .padding(10)
        .background(ZRETheme.surfaceElevated.opacity(0.6))
        .cornerRadius(10)
    }

    private func sliderRow(_ title: String, value: Float, range: ClosedRange<Float>, unit: String, onCommit: @escaping (Float) -> Void) -> some View {
        HStack {
            Text("\(title): \(String(format: "%.1f", value))\(unit)")
                .font(.caption2)
                .foregroundColor(ZRETheme.textSecondary)
                .frame(width: 115, alignment: .leading)
            Slider(value: Binding(get: { value }, set: { onCommit($0) }), in: range)
                .tint(ZRETheme.accentAmber)
        }
    }
}
