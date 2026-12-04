import AVFoundation
import Foundation

final class ZREAudioEngine: ObservableObject {
    @Published var masterVolume: Float = 0.70 {
        didSet { syncParams() }
    }
    @Published var engineVolume: Float = 0.65 {
        didSet { syncParams() }
    }
    @Published var tireVolume: Float = 0.55 {
        didSet { syncParams() }
    }
    @Published var sfxVolume: Float = 0.80 {
        didSet { syncParams() }
    }
    @Published var isMuted: Bool = false {
        didSet { syncParams() }
    }

    private final class DSPState {
        let lock = NSLock()
        var active = false
        var muted = false
        var master: Float = 0.70
        var engineGain: Float = 0.65
        var tireGain: Float = 0.55
        var sfxGain: Float = 0.80
        var rpm: Float = 950
        var throttle: Float = 0
        var slip: Float = 0
        var phase1: Float = 0
        var phase2: Float = 0
        var phaseSub: Float = 0
        var noiseSeed: UInt32 = 0x12345678
        var cueFreq: Float = 0
        var cueRemainingSamples: Int = 0
        var cuePhase: Float = 0
    }

    private let dsp = DSPState()
    private var engine: AVAudioEngine?
    private var sourceNode: AVAudioSourceNode?
    private var isStarted = false

    private func syncParams() {
        dsp.lock.lock()
        dsp.muted = isMuted
        dsp.master = masterVolume
        dsp.engineGain = engineVolume
        dsp.tireGain = tireVolume
        dsp.sfxGain = sfxVolume
        dsp.lock.unlock()
    }

    func start() {
        guard !isStarted else {
            dsp.lock.lock()
            dsp.active = true
            dsp.lock.unlock()
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            // Continue gracefully if simulator/audio session rejects activation
        }

        let avEngine = AVAudioEngine()
        let format = avEngine.outputNode.outputFormat(forBus: 0)
        let sampleRate = Float(max(format.sampleRate, 44100.0))
        let state = dsp

        let node = AVAudioSourceNode { _, _, frameCount, audioBufferList -> OSStatus in
            let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
            state.lock.lock()
            let active = state.active
            let muted = state.muted
            let master = state.master
            let engGain = state.engineGain
            let tireGain = state.tireGain
            let sfxGain = state.sfxGain
            let rpm = state.rpm
            let thr = state.throttle
            let slip = state.slip
            var p1 = state.phase1
            var p2 = state.phase2
            var pSub = state.phaseSub
            var seed = state.noiseSeed
            let cFreq = state.cueFreq
            var cRem = state.cueRemainingSamples
            var cPhase = state.cuePhase
            state.lock.unlock()

            let f1 = max(28.0, (rpm / 60.0) * 2.0)
            let f2 = f1 * 1.5
            let fSub = f1 * 0.5
            let twoPi = Float.pi * 2.0

            for frame in 0..<Int(frameCount) {
                var sample: Float = 0.0
                if active && !muted {
                    // Engine multi-harmonic rumble
                    p1 += twoPi * f1 / sampleRate
                    p2 += twoPi * f2 / sampleRate
                    pSub += twoPi * fSub / sampleRate
                    if p1 > twoPi { p1 -= twoPi }
                    if p2 > twoPi { p2 -= twoPi }
                    if pSub > twoPi { pSub -= twoPi }

                    let engSig = (sin(p1) * 0.45 + sin(p2) * 0.30 + sin(pSub) * 0.35) * (0.14 + thr * 0.18)
                    sample += engSig * engGain

                    // Tire screech bandpass-ish filtered noise
                    if slip > 0.20 {
                        seed = seed &* 1664525 &+ 1013904223
                        let white = (Float(seed & 0xFFFF) / 32768.0) - 1.0
                        let screechMod = sin(p2 * 4.0) * 0.5 + 0.5
                        sample += white * screechMod * min((slip - 0.20) * 0.45, 0.25) * tireGain
                    }
                }

                // Race Cue tone (always plays if not muted)
                if !muted && cRem > 0 && cFreq > 0 {
                    cPhase += twoPi * cFreq / sampleRate
                    if cPhase > twoPi { cPhase -= twoPi }
                    let env = min(Float(cRem) / (sampleRate * 0.06), 1.0)
                    sample += sin(cPhase) * 0.28 * env * sfxGain
                    cRem -= 1
                }

                sample = tanh(sample * master)
                for buf in abl {
                    if let ptr = buf.mData?.assumingMemoryBound(to: Float.self) {
                        ptr[frame] = sample
                    }
                }
            }

            state.lock.lock()
            state.phase1 = p1
            state.phase2 = p2
            state.phaseSub = pSub
            state.noiseSeed = seed
            state.cueRemainingSamples = cRem
            state.cuePhase = cPhase
            state.lock.unlock()
            return noErr
        }

        let monoOrOutFormat = AVAudioFormat(standardFormatWithSampleRate: Double(sampleRate), channels: format.channelCount) ?? format
        avEngine.attach(node)
        avEngine.connect(node, to: avEngine.mainMixerNode, format: monoOrOutFormat)
        do {
            try avEngine.start()
            self.engine = avEngine
            self.sourceNode = node
            self.isStarted = true
            dsp.lock.lock()
            dsp.active = true
            dsp.lock.unlock()
        } catch {
            // Audio device unavailable in headless/CI environment
        }
    }

    func setEnginePaused(_ paused: Bool) {
        dsp.lock.lock()
        dsp.active = !paused
        dsp.lock.unlock()
    }

    func stopEngineSound() {
        dsp.lock.lock()
        dsp.active = false
        dsp.rpm = 950
        dsp.throttle = 0
        dsp.slip = 0
        dsp.lock.unlock()
    }

    func updateVehicle(rpm: Float, throttle: Float, slipRatio: Float) {
        dsp.lock.lock()
        dsp.active = true
        dsp.rpm = rpm
        dsp.throttle = throttle
        dsp.slip = slipRatio
        dsp.lock.unlock()
    }

    func playCue(_ cue: String) {
        if !isStarted { start() }
        let freq: Float
        let durSec: Float
        switch cue {
        case "countdown_beep": freq = 523.25; durSec = 0.16
        case "go_horn": freq = 880.0; durSec = 0.34
        case "checkpoint_ping": freq = 698.46; durSec = 0.12
        case "lap_chime": freq = 987.77; durSec = 0.28
        case "finish_fanfare": freq = 1046.50; durSec = 0.55
        default: freq = 660.0; durSec = 0.15
        }
        dsp.lock.lock()
        dsp.cueFreq = freq
        dsp.cueRemainingSamples = Int(44100.0 * durSec)
        dsp.lock.unlock()
    }
}
