import AVFoundation
import CoreHaptics
import UIKit

/// Муркотіння: синтезований звук + вібрація. level: 0...1
final class Purr {
    /// One shared instance: SwiftUI can re-create a view's @State default many times,
    /// and several audio/haptic engines at once fight over the hardware.
    static let shared = Purr()

    private let engine = AVAudioEngine()

    /// one-shot sounds: bell jingle, reveal chimes, box taps
    enum Effect { case jingle, chime, secretChime, tap }
    private let fxPlayer = AVAudioPlayerNode()
    private var fxBuffers: [Effect: AVAudioPCMBuffer] = [:]
    /// Pet Magic sounds: a few takes of each, so they don't repeat exactly. Own player: a new one cuts the last.
    private let magicPlayer = AVAudioPlayerNode()
    private var magicBuffers: [MagicSound: [AVAudioPCMBuffer]] = [:]
    /// meows and hisses get their own player, so a new one cuts off the last one
    /// instead of queueing behind a long chime
    private let voicePlayer = AVAudioPlayerNode()
    /// shifts the recorded meows up or down, so each cat gets its own voice
    private let voicePitch = AVAudioUnitTimePitch()
    private var clips: [String: AVAudioPCMBuffer] = [:]   // main thread
    private var lastClip = ""
    private let haptics: HapticPurr
    fileprivate var level: Float = 0
    fileprivate var pitch: Float = 110
    fileprivate var rate: Float = 24
    fileprivate var rough: Float = 0.2

    init() {
        let session = AVAudioSession.sharedInstance()
        // .playback грає і при вимкненому дзвінку (беззвучний перемикач), .ambient — ні
        try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        haptics = HapticPurr()

        // Fixed rate: the mixer converts to the hardware rate, and we don't have to
        // query the output format before the session is active.
        let sampleRate: Double = 44100
        let rate = Float(sampleRate)
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!

        var current: Float = 0
        var modPhase: Float = 0
        var carPhase: Float = 0
        var lowpass: Float = 0

        let node = AVAudioSourceNode(format: format) { [unowned self] _, _, frames, audioBufferList -> OSStatus in
            let buffers = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let target = self.level
            let pitchHz = self.pitch, rateHz = self.rate, rough = self.rough
            for i in 0..<Int(frames) {
                current += (target - current) * 0.0004
                modPhase += 2 * Float.pi * rateHz / rate     // ~24 Гц — "ритм" муркотіння
                carPhase += 2 * Float.pi * pitchHz / rate    // низький тон
                if modPhase > 2 * Float.pi { modPhase -= 2 * Float.pi }
                if carPhase > 2 * Float.pi { carPhase -= 2 * Float.pi }
                lowpass += 0.03 * (Float.random(in: -1...1) - lowpass)
                let envelope: Float = 0.6 + 0.4 * sin(modPhase)
                let tone: Float = sin(carPhase) * (0.6 - 0.3 * rough) + lowpass * (1.0 + 2.0 * rough)
                let sample: Float = tone * envelope * current * 0.35
                for buffer in buffers {
                    buffer.mData?.assumingMemoryBound(to: Float.self)[i] = sample
                }
            }
            return noErr
        }
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        engine.attach(fxPlayer)
        engine.connect(fxPlayer, to: engine.mainMixerNode, format: format)
        fxBuffers = Purr.makeEffects(format: format)
        engine.attach(magicPlayer)
        engine.connect(magicPlayer, to: engine.mainMixerNode, format: format)
        magicBuffers = Purr.makeMagicSounds(format: format)
        engine.attach(voicePlayer)
        engine.attach(voicePitch)
        engine.connect(voicePlayer, to: voicePitch, format: format)
        engine.connect(voicePitch, to: engine.mainMixerNode, format: format)
        // real cat recordings (Assets.xcassets/CatSounds), decoded off the main thread
        DispatchQueue.global(qos: .utility).async { [weak self] in
            var loaded: [String: AVAudioPCMBuffer] = [:]
            for name in CatSound.allClips {
                if let b = Purr.loadClip(name, format: format) { loaded[name] = b }
            }
            DispatchQueue.main.async { [weak self] in self?.clips = loaded }
        }
        restart()   // activates the session and starts the engine off the main thread

        NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification,
                                               object: nil, queue: .main) { [weak self] note in
            guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  AVAudioSession.InterruptionType(rawValue: raw) == .ended else { return }
            self?.restart()
        }
        NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange,
                                               object: engine, queue: .main) { [weak self] _ in
            self?.restart()
        }
    }

    private var restarting = false   // main thread only

    /// Activating the audio session can block, so it never runs on the main thread.
    private func restart() {
        guard !restarting else { return }
        restarting = true
        DispatchQueue.global(qos: .userInitiated).async { [engine] in
            try? AVAudioSession.sharedInstance().setActive(true)
            if !engine.isRunning { try? engine.start() }
            DispatchQueue.main.async { [weak self] in self?.restarting = false }
        }
    }

    func update(level value: Float, pitch: Float, rate: Float, rough: Float) {
        self.pitch = pitch
        self.rate = rate
        self.rough = rough
        setLevel(value)
    }

    func play(_ effect: Effect) {
        guard let buffer = fxBuffers[effect] else { return }
        guard engine.isRunning else { restart(); return }
        // a new jingle replaces the one still ringing instead of queueing behind it
        fxPlayer.scheduleBuffer(buffer, at: nil, options: effect == .jingle ? .interrupts : [], completionHandler: nil)
        if !fxPlayer.isPlaying { fxPlayer.play() }
    }

    /// A Pet Magic's little sound (cuts off the one before, so they never pile up).
    func playMagic(_ sound: MagicSound) {
        guard let buffer = magicBuffers[sound]?.randomElement() else { return }
        guard engine.isRunning else { restart(); return }
        magicPlayer.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
        if !magicPlayer.isPlaying { magicPlayer.play() }
    }

    /// Silences everything right away: bells and chimes (queued ones too), meows, the purr and its vibration.
    /// Called when the player picks another cat or a screen or pop-up opens.
    func stopAll() {
        if engine.isRunning {
            fxPlayer.stop()      // also drops buffers still waiting to play
            magicPlayer.stop()
            voicePlayer.stop()
        }
        level = 0                // the purr fades out within a few milliseconds
        haptics.setLevel(0)
    }

    /// a short meow or hiss in this cat's voice
    func say(_ sound: CatSound, cat catID: String) {
        let voice = CatVoice.of(catID)
        let names = sound.clips(voice)
        // never the same recording twice in a row
        guard let name = names.filter({ $0 != lastClip || names.count == 1 }).randomElement(),
              let buffer = clips[name] else { return }
        guard engine.isRunning else { restart(); return }
        lastClip = name
        let cents = CatVoice.cents(catID) + sound.extraCents
        voicePitch.pitch = sound.isHiss ? cents * 0.5 : cents
        voicePlayer.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
        if !voicePlayer.isPlaying { voicePlayer.play() }
        if sound.isHiss { haptics.transient(intensity: 0.5, sharpness: 0.9) }
    }

    /// The clips are plain 16-bit mono 44.1 kHz WAV files stored as data assets.
    private static func loadClip(_ name: String, format: AVAudioFormat) -> AVAudioPCMBuffer? {
        guard let data = NSDataAsset(name: name)?.data, data.count > 44 else { return nil }
        let bytes = [UInt8](data)
        var i = 12   // skip "RIFF" <size> "WAVE"
        while i + 8 <= bytes.count {
            let id = String(decoding: bytes[i..<i + 4], as: UTF8.self)
            let size = Int(bytes[i + 4]) | Int(bytes[i + 5]) << 8 | Int(bytes[i + 6]) << 16 | Int(bytes[i + 7]) << 24
            if id == "data" {
                let start = i + 8
                let count = min(size, bytes.count - start) / 2
                guard count > 0,
                      let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count)),
                      let ch = b.floatChannelData else { return nil }
                b.frameLength = AVAudioFrameCount(count)
                for k in 0..<count {
                    let v = Int16(bitPattern: UInt16(bytes[start + 2 * k]) | UInt16(bytes[start + 2 * k + 1]) << 8)
                    ch[0][k] = Float(v) / 32768
                }
                return b
            }
            i += 8 + size + (size & 1)
        }
        return nil
    }

    func tapHaptic(_ strength: Float) { haptics.transient(intensity: min(1, strength), sharpness: 0.5) }
    func revealHaptic(secret: Bool) { haptics.reveal(secret: secret) }

    /// Small synthesized bells, rendered once at start-up.
    private static func makeEffects(format: AVAudioFormat) -> [Effect: AVAudioPCMBuffer] {
        let sr = Float(format.sampleRate)
        func buffer(_ seconds: Float, _ f: (Float) -> Float) -> AVAudioPCMBuffer? {
            let n = AVAudioFrameCount(seconds * sr)
            guard let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: n), let ch = b.floatChannelData else { return nil }
            b.frameLength = n
            for i in 0..<Int(n) { ch[0][i] = f(Float(i) / sr) }
            return b
        }
        func bell(_ t: Float, _ freq: Float, _ decay: Float) -> Float {
            guard t >= 0 else { return 0 }
            let attack: Float = min(1, t * 400)
            let e1: Float = exp(-t * decay)
            let e2: Float = exp(-t * decay * 2)
            let w: Float = 2 * Float.pi * freq * t
            let partials: Float = sin(w) + 0.5 * e1 * sin(w * 2.76) + 0.25 * e2 * sin(w * 5.4)
            return attack * e1 * partials
        }
        var out: [Effect: AVAudioPCMBuffer] = [:]
        out[.jingle] = buffer(0.9) { t in
            0.10 * (bell(t, 1568, 7) + bell(t - 0.07, 1760, 7) + bell(t - 0.16, 2093, 8) + bell(t - 0.22, 1568, 9))
        }
        out[.chime] = buffer(1.4) { t in
            0.12 * (bell(t, 1047, 4) + bell(t - 0.12, 1319, 4) + bell(t - 0.24, 1568, 4))
        }
        out[.secretChime] = buffer(2.2) { t in
            let a: Float = bell(t, 1047, 3) + bell(t - 0.12, 1319, 3) + bell(t - 0.24, 1568, 3)
            let b: Float = bell(t - 0.36, 2093, 3) + bell(t - 0.5, 2637, 2.5)
            return 0.10 * (a + b)
        }
        out[.tap] = buffer(0.25) { t in 0.45 * sin(2 * Float.pi * 110 * t) * exp(-t * 22) }
        return out
    }

    /// Pet Magic sounds, synthesized once at start-up. Kept quiet so they sit under the purr.
    private static func makeMagicSounds(format: AVAudioFormat) -> [MagicSound: [AVAudioPCMBuffer]] {
        let sr = Float(format.sampleRate)
        func buffer(_ seconds: Float, _ f: (Float) -> Float) -> AVAudioPCMBuffer? {
            let n = AVAudioFrameCount(seconds * sr)
            guard let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: n), let ch = b.floatChannelData else { return nil }
            b.frameLength = n
            for i in 0..<Int(n) {
                // a short fade at the very end, so nothing clicks
                let edge = min(1, Float(Int(n) - i) / (sr * 0.01))
                ch[0][i] = f(Float(i) / sr) * edge
            }
            return b
        }
        func bell(_ t: Float, _ freq: Float, _ decay: Float) -> Float {
            guard t >= 0 else { return 0 }
            let w = 2 * Float.pi * freq * t
            let e = exp(-t * decay)
            return min(1, t * 500) * e * (sin(w) + 0.4 * e * sin(w * 2.76))
        }
        /// wooden mallet: a round tone with a quick knock
        func marimba(_ t: Float, _ freq: Float) -> Float {
            guard t >= 0 else { return 0 }
            let w = 2 * Float.pi * freq * t
            return min(1, t * 800) * exp(-t * 7) * (sin(w) + 0.25 * exp(-t * 30) * sin(w * 4))
        }
        /// soft noise, smoothed (a one-pole low-pass); `seed` picks the take. Call it once per sample, in order.
        func noiseMaker(_ seed: UInt32, smooth: Float) -> () -> Float {
            var state = seed
            var low: Float = 0
            return {
                state = state &* 1664525 &+ 1013904223
                let white = Float(state >> 8) / Float(1 << 24) * 2 - 1
                low += smooth * (white - low)
                return low
            }
        }
        var out: [MagicSound: [AVAudioPCMBuffer]] = [:]
        // high little twinkles
        let twinkles: [[Float]] = [[2637, 3136], [2349, 2960], [2793, 3520]]
        out[.twinkle] = twinkles.compactMap { f in
            buffer(0.7) { t in 0.05 * (bell(t, f[0], 9) + bell(t - 0.07, f[1], 10)) }
        }
        // a wind chime: five soft bells from a pentatonic scale
        let chimes: [[Float]] = [[1568, 2093, 1760, 2637, 2349], [2093, 1760, 2349, 1568, 2637]]
        out[.shimmer] = chimes.compactMap { fs in
            buffer(1.3) { t in
                var v: Float = 0
                for (k, f) in fs.enumerated() { v += bell(t - Float(k) * 0.06, f, 5) }
                return 0.03 * v
            }
        }
        // sleigh bells
        out[.bells] = [0, 1].compactMap { (take: Int) in
            buffer(0.8) { t in
                var v: Float = 0
                for k in 0..<6 { v += bell(t - Float(k) * 0.045, k % 2 == take ? 2349 : 2793, 13) }
                return 0.04 * v
            }
        }
        // a soft bubble pop: a quick upward slide
        let pops: [Float] = [320, 420, 520]
        out[.pop] = pops.compactMap { f0 in
            buffer(0.18) { t in
                let phase: Float = 2 * Float.pi * (f0 * t + 2200 * t * t)
                return 0.18 * sin(phase) * exp(-t * 28) * min(1, t * 600)
            }
        }
        // a little Christmas music box: four soft plinks, a few different tunes
        func plink(_ t: Float, _ freq: Float) -> Float {
            guard t >= 0 else { return 0 }
            let w = 2 * Float.pi * freq * t
            return min(1, t * 900) * exp(-t * 6) * (sin(w) + 0.3 * exp(-t * 12) * sin(w * 3) + 0.12 * sin(w * 5.4) * exp(-t * 25))
        }
        let boxTunes: [[Float]] = [[1047, 1319, 1568, 1319], [1568, 1397, 1319, 1175], [1175, 1568, 1319, 1047]]
        out[.musicBox] = boxTunes.compactMap { notes in
            buffer(1.3) { t in
                var v: Float = 0
                for (k, f) in notes.enumerated() { v += plink(t - Float(k) * 0.13, f) }
                return 0.06 * v
            }
        }
        // three marimba notes, a few different tunes
        let tunes: [[Float]] = [[523, 659, 784], [784, 659, 880], [587, 784, 988], [659, 523, 784]]
        out[.notes] = tunes.compactMap { notes in
            buffer(1.0) { t in 0.08 * (marimba(t, notes[0]) + marimba(t - 0.16, notes[1]) + marimba(t - 0.32, notes[2])) }
        }
        // a party popper: a puff of air, then a sprinkle of bells
        let popperSeeds: [UInt32] = [3, 11]
        out[.popper] = popperSeeds.compactMap { seed in
            let noise = noiseMaker(seed, smooth: 0.5)
            return buffer(0.9) { t in
                let puff: Float = 0.16 * noise() * exp(-t * 30)
                let sprinkle: Float = bell(t - 0.06, 2637, 8) + bell(t - 0.1, 3136, 8) + bell(t - 0.15, 2349, 8)
                return puff + 0.025 * sprinkle
            }
        }
        // soft paw taps
        let taps: [[Float]] = [[170, 150], [190, 160]]
        out[.patter] = taps.compactMap { f in
            buffer(0.35) { t in
                let a: Float = sin(2 * Float.pi * f[0] * t) * exp(-t * 35)
                let b: Float = t >= 0.13 ? sin(2 * Float.pi * f[1] * (t - 0.13)) * exp(-(t - 0.13) * 35) : 0
                return 0.22 * (a + b)
            }
        }
        // leaves rustling: a gentle swell of noise
        let rustleSeeds: [UInt32] = [5, 23]
        out[.rustle] = rustleSeeds.compactMap { seed in
            let noise = noiseMaker(seed, smooth: 0.25)
            return buffer(0.5) { t in 0.07 * noise() * sin(Float.pi * min(1, t / 0.5)) }
        }
        return out
    }

    func setLevel(_ value: Float) {
        level = value * 0.9
        if value > 0.04, !engine.isRunning { restart() }
        haptics.setLevel(value)
    }
}

/// Вібрація-муркотіння: короткі імпульси ~20 разів на секунду в циклі.
final class HapticPurr {
    private var engine: CHHapticEngine?
    private var player: CHHapticAdvancedPatternPlayer?
    private var running = false
    private var needsRebuild = false
    private var lastSent: Float = -1
    private var lastRebuild = Date.distantPast
    private let supported = CHHapticEngine.capabilitiesForHardware().supportsHaptics

    init() { prepare() }

    private func prepare() {
        guard supported else { return }
        do {
            let e = try CHHapticEngine()
            e.isAutoShutdownEnabled = false
            // Called on a private queue: hop to main before touching our state.
            e.stoppedHandler = { [weak self] _ in
                DispatchQueue.main.async { self?.running = false; self?.needsRebuild = true }
            }
            e.resetHandler = { [weak self] in
                DispatchQueue.main.async { self?.running = false; self?.needsRebuild = true }
            }
            try e.start()
            engine = e
            makePlayer()
        } catch {
            engine = nil
            player = nil
        }
    }

    private func rebuild() {
        guard Date().timeIntervalSince(lastRebuild) > 0.5 else { return }   // no rebuild storms
        lastRebuild = Date()
        needsRebuild = false
        try? player?.stop(atTime: CHHapticTimeImmediate)
        player = nil
        engine?.stop()
        engine = nil
        running = false
        lastSent = -1
        prepare()
    }

    private func makePlayer() {
        var events: [CHHapticEvent] = []
        for i in 0..<20 {
            let params = [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 1),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.15)
            ]
            events.append(CHHapticEvent(eventType: .hapticContinuous,
                                        parameters: params,
                                        relativeTime: Double(i) * 0.05,
                                        duration: 0.03))
        }
        do {
            let pattern = try CHHapticPattern(events: events, parameters: [])
            let p = try engine?.makeAdvancedPlayer(with: pattern)
            p?.loopEnabled = true
            player = p
            running = false
        } catch {
            player = nil
        }
    }

    /// one short tap (box shakes)
    func transient(intensity: Float, sharpness: Float) {
        play([CHHapticEvent(eventType: .hapticTransient,
                            parameters: [CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                                         CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)],
                            relativeTime: 0)])
    }

    /// basic cat: a quick triple tap; secret cat: a rising roll and a long hum
    func reveal(secret: Bool) {
        var events: [CHHapticEvent] = []
        let n = secret ? 8 : 3
        for i in 0..<n {
            let v: Float = secret ? 0.55 + 0.05 * Float(i) : 0.9
            events.append(CHHapticEvent(eventType: .hapticTransient,
                                        parameters: [CHHapticEventParameter(parameterID: .hapticIntensity, value: v),
                                                     CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.6)],
                                        relativeTime: Double(i) * (secret ? 0.09 : 0.1)))
        }
        if secret {
            events.append(CHHapticEvent(eventType: .hapticContinuous,
                                        parameters: [CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.8),
                                                     CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.3)],
                                        relativeTime: Double(n) * 0.09, duration: 0.6))
        }
        play(events)
    }

    private func play(_ events: [CHHapticEvent]) {
        guard supported else { return }
        if engine == nil || needsRebuild { rebuild() }
        guard let engine,
              let pattern = try? CHHapticPattern(events: events, parameters: []),
              let p = try? engine.makePlayer(with: pattern) else { return }
        try? p.start(atTime: CHHapticTimeImmediate)
    }

    func setLevel(_ value: Float) {
        guard supported else { return }
        if value > 0.04 {
            if engine == nil || player == nil || needsRebuild { rebuild() }
            guard let player else { return }
            do {
                if !running {
                    try player.start(atTime: CHHapticTimeImmediate)
                    running = true
                    lastSent = -1
                }
                let v = min(1, 0.25 + value)
                if abs(v - lastSent) > 0.02 {
                    let dp = CHHapticDynamicParameter(parameterID: .hapticIntensityControl,
                                                      value: v,
                                                      relativeTime: 0)
                    try player.sendParameters([dp], atTime: CHHapticTimeImmediate)
                    lastSent = v
                }
            } catch {
                running = false
                needsRebuild = true
            }
        } else if running {
            try? player?.stop(atTime: CHHapticTimeImmediate)
            running = false
        }
    }
}

// MARK: - Cat voice: meows and hisses

/// Each cat has its own voice: big, calm cats sound low, small and chatty ones squeak.
enum CatVoice {
    case low, mid, high

    static func of(_ catID: String) -> CatVoice {
        switch catID {
        case "blue", "black", "reindeer", "cocoa", "vanilla", "stardust": return .low
        case "siamese", "white", "elf", "frost", "peach", "bubblegum": return .high
        default: return .mid   // ginger, greytabby, gingerbread, midnight, coral, mint, and any new cat
        }
    }

    /// pitch shift in cents: the voice group, plus a small nudge per cat
    /// so two cats in the same group still sound a bit different
    static func cents(_ catID: String) -> Float {
        let base: Float
        switch of(catID) { case .low: base = -100; case .mid: base = 0; case .high: base = 200 }
        let nudge = Float(catID.unicodeScalars.reduce(0) { $0 + Int($1.value) } % 5 - 2) * 30
        return base + nudge
    }
}

/// Short complaints, under a second each, cut from real cat recordings (see SOUND-CREDITS.md).
enum CatSound: CaseIterable {
    case mew, mewQuestion, mrrow, shh, hiss, spit

    /// the comic word that pops up with the sound
    var word: String {
        switch self {
        case .mew: return "Mew!"
        case .mewQuestion: return "Mew?!"
        case .mrrow: return "Mrrow!"
        case .shh: return "Shhh!"
        case .hiss: return "Hss!"
        case .spit: return "Hsss!"
        }
    }
    var isHiss: Bool { self == .shh || self == .hiss || self == .spit }
    /// "Mew?!" is the same meow, just a little higher, like a surprised question
    var extraCents: Float { self == .mewQuestion ? 150 : 0 }

    /// data-asset names of the recordings this sound can use
    func clips(_ voice: CatVoice) -> [String] {
        switch self {
        case .shh: return ["cat-shh-1"]
        case .hiss: return ["cat-hiss-1"]
        case .spit: return ["cat-hiss-1"]   // the spit clip sounded off; reuse the hiss
        case .mew, .mewQuestion:
            switch voice {
            case .low: return ["cat-meow-low-1", "cat-meow-low-2", "cat-meow-low-3"]
            case .mid: return ["cat-meow-mid-1", "cat-meow-mid-2"]
            case .high: return ["cat-meow-high-2", "cat-meow-mid-1"]   // mid-1 is pitched up for high cats
            }
        case .mrrow:
            switch voice {
            case .low: return ["cat-mrrow-low-1"]
            case .mid: return ["cat-mrrow-mid-1", "cat-mrrow-mid-2"]
            case .high: return ["cat-mrrow-mid-1"]   // pitched up for high cats
            }
        }
    }

    static var allClips: Set<String> {
        var all = Set<String>()
        for sound in allCases {
            for voice in [CatVoice.low, .mid, .high] { all.formUnion(sound.clips(voice)) }
        }
        return all
    }
}
