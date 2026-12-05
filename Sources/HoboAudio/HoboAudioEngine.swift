import AVFoundation
import Foundation
import HoboCore

public final class HoboAudioEngine: @unchecked Sendable {
    private let lock = NSLock()
    private let silentModeEnabled: Bool
    private var mutedStorage: Bool = false
    private var synthCore: StreetBrawlSynthCore

    private var audioEngine: AVAudioEngine?
    private var sourceNode: AVAudioSourceNode?
    private var engineStarted: Bool = false

    public var isMuted: Bool {
        get {
            lock.lock()
            defer { lock.unlock() }
            return mutedStorage
        }
        set {
            lock.lock()
            mutedStorage = newValue
            synthCore.isMuted = newValue
            lock.unlock()
        }
    }

    /// silentMode 为 true（或环境变量 HOBO_SILENT=1 / --self-test）时，绝对禁止触碰硬件音频输出！
    public init(silentMode: Bool = false) {
        let env = ProcessInfo.processInfo.environment
        let args = CommandLine.arguments
        let forcedSilent = silentMode
            || env["HOBO_SILENT"] == "1"
            || env["HOBO_HEADLESS"] == "1"
            || env["XCTestConfigurationFilePath"] != nil
            || NSClassFromString("XCTestCase") != nil
            || args.contains("--self-test")
            || args.contains("verify-game")
            || args.contains("audio-check")
            || args.contains("simulate")
            || args.contains("snapshot")
            || args.contains("render-icon")
            || args.contains("render-assets")
            || args.contains("bench")

        self.silentModeEnabled = forcedSilent
        self.synthCore = StreetBrawlSynthCore(sampleRate: 48_000.0)

        if !forcedSilent {
            setupHardwareAudioIfPermitted()
        }
    }

    deinit {
        if !silentModeEnabled, let engine = audioEngine, engine.isRunning {
            engine.stop()
        }
    }

    public func setMusicTrack(_ track: HoboMusicTrack?) {
        lock.lock()
        synthCore.setMusicTrack(track)
        lock.unlock()
    }

    public func trigger(_ event: HoboAudioEvent) {
        lock.lock()
        synthCore.triggerSFX(event)
        lock.unlock()
    }

    public func stopAll() {
        lock.lock()
        synthCore.stopAll()
        lock.unlock()
    }

    /// 纯内存离线渲染诊断（零外放！校验全部音轨与全部音效 RMS 非零、峰值无削波 <= 0.95、无 NaN）
    public static func runSilentDiagnostics() -> HoboAudioDiagnosticsReport {
        let sampleRate = 48_000.0
        var maxPeak = 0.0
        var minRMS = Double.greatestFiniteMagnitude
        var hasNaNOrInf = false
        var verifiedTracks = 0
        var verifiedSFX = 0

        for track in HoboMusicTrack.allCases {
            var core = StreetBrawlSynthCore(sampleRate: sampleRate)
            core.setMusicTrack(track)
            let frameCount = Int(sampleRate * 2.0)
            var sumSq = 0.0
            var trackPeak = 0.0

            for _ in 0..<frameCount {
                let (l, r) = core.nextStereoSample()
                if !l.isFinite || !r.isFinite {
                    hasNaNOrInf = true
                } else {
                    let dl = Double(l)
                    let dr = Double(r)
                    let p = max(abs(dl), abs(dr))
                    if p > trackPeak { trackPeak = p }
                    sumSq += 0.5 * (dl * dl + dr * dr)
                }
            }

            let rms = sqrt(sumSq / Double(max(1, frameCount)))
            if trackPeak > maxPeak { maxPeak = trackPeak }
            if rms < minRMS { minRMS = rms }
            if rms > 0.01 && trackPeak <= 0.95 && !hasNaNOrInf {
                verifiedTracks += 1
            }
        }

        for event in HoboAudioEvent.allCases {
            var core = StreetBrawlSynthCore(sampleRate: sampleRate)
            core.setMusicTrack(nil)
            core.triggerSFX(event)
            let duration = StreetBrawlSynthCore.duration(for: event)
            let frameCount = max(2400, Int(sampleRate * duration))
            var sumSq = 0.0
            var eventPeak = 0.0

            for _ in 0..<frameCount {
                let (l, r) = core.nextStereoSample()
                if !l.isFinite || !r.isFinite {
                    hasNaNOrInf = true
                } else {
                    let dl = Double(l)
                    let dr = Double(r)
                    let p = max(abs(dl), abs(dr))
                    if p > eventPeak { eventPeak = p }
                    sumSq += 0.5 * (dl * dl + dr * dr)
                }
            }

            let rms = sqrt(sumSq / Double(max(1, frameCount)))
            if eventPeak > maxPeak { maxPeak = eventPeak }
            if rms < minRMS { minRMS = rms }
            if rms > 0.004 && eventPeak <= 0.95 && !hasNaNOrInf {
                verifiedSFX += 1
            }
        }

        // Simultaneous stress-test: Boss music + 6 heavy bodily/explosion SFX together
        do {
            var stressCore = StreetBrawlSynthCore(sampleRate: sampleRate)
            stressCore.setMusicTrack(.bossRampage)
            stressCore.triggerSFX(.truckExplosion)
            stressCore.triggerSFX(.comboPoopBlast)
            stressCore.triggerSFX(.comboVomit)
            stressCore.triggerSFX(.trashCanClang)
            stressCore.triggerSFX(.bottleShatter)
            stressCore.triggerSFX(.bellySlam)
            for _ in 0..<24_000 {
                let (l, r) = stressCore.nextStereoSample()
                if !l.isFinite || !r.isFinite {
                    hasNaNOrInf = true
                } else {
                    let p = max(abs(Double(l)), abs(Double(r)))
                    if p > maxPeak { maxPeak = p }
                }
            }
        }

        if minRMS == Double.greatestFiniteMagnitude {
            minRMS = 0.0
        }

        let allTracksOK = (verifiedTracks == HoboMusicTrack.allCases.count)
        let allSFXOK = (verifiedSFX == HoboAudioEvent.allCases.count)
        let healthy = allTracksOK && allSFXOK && !hasNaNOrInf && maxPeak <= 0.95 && minRMS > 0.004

        return HoboAudioDiagnosticsReport(
            healthy: healthy,
            sampleRate: sampleRate,
            tracksVerified: verifiedTracks,
            sfxVerified: verifiedSFX,
            maxPeakAmplitude: maxPeak,
            minRMSAmplitude: minRMS,
            hasNaNOrInf: hasNaNOrInf
        )
    }

    private func setupHardwareAudioIfPermitted() {
        guard !silentModeEnabled else { return }

        let engine = AVAudioEngine()
        let outputFormat = engine.outputNode.inputFormat(forBus: 0)
        let hwRate = outputFormat.sampleRate > 8_000 ? outputFormat.sampleRate : 48_000.0

        lock.lock()
        synthCore.setSampleRate(hwRate)
        lock.unlock()

        guard let renderFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: hwRate,
            channels: 2,
            interleaved: false
        ) else {
            return
        }

        let node = AVAudioSourceNode(format: renderFormat) { [weak self] _, _, frameCount, audioBufferList -> OSStatus in
            let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let count = Int(frameCount)

            guard let self = self else {
                for buf in abl {
                    if let ptr = buf.mData?.assumingMemoryBound(to: Float.self) {
                        ptr.initialize(repeating: 0, count: count * Int(max(1, buf.mNumberChannels)))
                    }
                }
                return noErr
            }

            self.lock.lock()
            defer { self.lock.unlock() }

            if abl.count >= 2,
               let leftPtr = abl[0].mData?.assumingMemoryBound(to: Float.self),
               let rightPtr = abl[1].mData?.assumingMemoryBound(to: Float.self) {
                for i in 0..<count {
                    let (l, r) = self.synthCore.nextStereoSample()
                    leftPtr[i] = l
                    rightPtr[i] = r
                }
            } else if abl.count == 1,
                      let ptr = abl[0].mData?.assumingMemoryBound(to: Float.self) {
                let channels = Int(max(1, abl[0].mNumberChannels))
                for i in 0..<count {
                    let (l, r) = self.synthCore.nextStereoSample()
                    if channels >= 2 {
                        ptr[i * channels] = l
                        ptr[i * channels + 1] = r
                        for c in 2..<channels {
                            ptr[i * channels + c] = 0
                        }
                    } else {
                        ptr[i] = 0.5 * (l + r)
                    }
                }
            }
            return noErr
        }

        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: renderFormat)
        engine.mainMixerNode.outputVolume = 0.85

        do {
            try engine.start()
            self.audioEngine = engine
            self.sourceNode = node
            self.engineStarted = true
        } catch {
            self.audioEngine = nil
            self.sourceNode = nil
            self.engineStarted = false
        }
    }
}

// MARK: - Zero-Allocation Real-Time DSP Synthesizer Core

private struct SFXVoice: Sendable {
    var active: Bool = false
    var event: HoboAudioEvent = .uiClick
    var age: Double = 0.0
    var duration: Double = 0.1
    var phase1: Double = 0.0
    var phase2: Double = 0.0
    var phase3: Double = 0.0
    var lpState: Double = 0.0
    var bpState: Double = 0.0
    var rng: UInt32 = 0x1234_5678
    var pan: Double = 0.0
}

private struct StreetBrawlSynthCore: Sendable {
    private static let twoPi = Double.pi * 2.0
    private static let maxVoices = 16

    var sampleRate: Double
    var invSampleRate: Double
    var isMuted: Bool = false

    private var currentTrack: HoboMusicTrack? = nil
    private var musicTime: Double = 0.0
    private var bassPhase: Double = 0.0
    private var bassSubPhase: Double = 0.0
    private var chordPhase1: Double = 0.0
    private var chordPhase2: Double = 0.0
    private var chordPhase3: Double = 0.0
    private var leadPhase: Double = 0.0
    private var drumPhase: Double = 0.0
    private var wahLP: Double = 0.0
    private var wahBP: Double = 0.0
    private var guitarLP: Double = 0.0
    private var musicRNG: UInt32 = 0xA3F1_9C55
    private var voiceCounter: UInt32 = 1
    private var voices: [SFXVoice]

    init(sampleRate: Double) {
        let validRate = max(8_000.0, sampleRate)
        self.sampleRate = validRate
        self.invSampleRate = 1.0 / validRate
        self.voices = Array(repeating: SFXVoice(), count: Self.maxVoices)
    }

    mutating func setSampleRate(_ newRate: Double) {
        let validRate = max(8_000.0, newRate)
        self.sampleRate = validRate
        self.invSampleRate = 1.0 / validRate
    }

    mutating func setMusicTrack(_ track: HoboMusicTrack?) {
        if currentTrack != track {
            currentTrack = track
            musicTime = 0.0
            bassPhase = 0.0
            bassSubPhase = 0.0
            chordPhase1 = 0.0
            chordPhase2 = 0.0
            chordPhase3 = 0.0
            leadPhase = 0.0
            drumPhase = 0.0
            wahLP = 0.0
            wahBP = 0.0
            guitarLP = 0.0
        }
    }

    mutating func stopAll() {
        currentTrack = nil
        for i in 0..<Self.maxVoices {
            voices[i].active = false
        }
    }

    static func duration(for event: HoboAudioEvent) -> Double {
        switch event {
        case .uiClick: return 0.085
        case .uiConfirm: return 0.28
        case .passwordError: return 0.34
        case .punchLight: return 0.14
        case .punchHeavy: return 0.22
        case .bellySlam: return 0.30
        case .kickLight: return 0.16
        case .headbuttCrack: return 0.21
        case .muleKickLaunch: return 0.28
        case .slideKickWhoosh: return 0.32
        case .propPickup: return 0.15
        case .trashCanClang: return 0.46
        case .bottleShatter: return 0.38
        case .comboSpit: return 0.26
        case .comboSnot: return 0.30
        case .comboBelch: return 0.56
        case .comboFart: return 0.48
        case .comboVomit: return 0.72
        case .comboPoopBlast: return 0.78
        case .comboUnlockedJingle: return 0.62
        case .truckHorn: return 0.58
        case .truckExplosion: return 0.92
        case .policeSiren: return 0.68
        case .checkpointFanfare: return 0.66
        case .playerHurt: return 0.24
        case .gameOverPop: return 0.86
        }
    }

    mutating func triggerSFX(_ event: HoboAudioEvent) {
        voiceCounter &+= 1
        var targetIndex = 0
        var oldestAge = -1.0
        var foundFree = false

        for i in 0..<Self.maxVoices {
            if !voices[i].active {
                targetIndex = i
                foundFree = true
                break
            }
            if voices[i].age > oldestAge {
                oldestAge = voices[i].age
                targetIndex = i
            }
        }
        _ = foundFree

        let panJitter = Double((Int(voiceCounter % 5) - 2)) * 0.08
        voices[targetIndex] = SFXVoice(
            active: true,
            event: event,
            age: 0.0,
            duration: Self.duration(for: event),
            phase1: 0.0,
            phase2: 0.0,
            phase3: 0.0,
            lpState: 0.0,
            bpState: 0.0,
            rng: 0x6D2B_79F5 ^ (voiceCounter &* 0x9E37_79B9),
            pan: panJitter
        )
    }

    mutating func nextStereoSample() -> (Float, Float) {
        var mixL = 0.0
        var mixR = 0.0

        if let track = currentTrack {
            let (mL, mR) = renderMusicSample(track: track)
            mixL += mL
            mixR += mR
            musicTime += invSampleRate
            if musicTime > 3_600.0 {
                musicTime -= 3_600.0
            }
        }

        for i in 0..<Self.maxVoices {
            if voices[i].active {
                let (sL, sR) = renderSFXVoice(at: i)
                mixL += sL
                mixR += sR
                voices[i].age += invSampleRate
                if voices[i].age >= voices[i].duration {
                    voices[i].active = false
                }
            }
        }

        if isMuted {
            return (0.0, 0.0)
        }

        let outL = Self.softLimit(mixL)
        let outR = Self.softLimit(mixR)
        return (outL, outR)
    }

    @inline(__always)
    private static func softLimit(_ x: Double) -> Float {
        guard x.isFinite else { return 0.0 }
        // Smooth rational saturator strictly bounded inside [-0.89, 0.89]
        let scaled = x * 0.92
        let shaped = scaled / (1.0 + abs(scaled) * 0.85)
        let clamped = max(-0.89, min(0.89, shaped * 0.94))
        return Float(clamped)
    }

    @inline(__always)
    private static func nextWhiteNoise(_ state: inout UInt32) -> Double {
        var x = state == 0 ? 0x9E37_79B9 : state
        x ^= x << 13
        x ^= x >> 17
        x ^= x << 5
        state = x
        return (Double(x & 0xFFFF) / 32767.5) - 1.0
    }

    @inline(__always)
    private static func midiFreq(_ midi: Double) -> Double {
        440.0 * pow(2.0, (midi - 69.0) / 12.0)
    }

    @inline(__always)
    private static func wrapPhase(_ phase: inout Double, freq: Double, invSR: Double) {
        phase += freq * invSR
        if phase >= 1.0 {
            phase -= floor(phase)
        } else if phase < 0.0 {
            phase -= floor(phase)
        }
    }

    // MARK: - 4 Street-Funk / Punk / Boss / Prison Jazz Music Tracks

    private mutating func renderMusicSample(track: HoboMusicTrack) -> (Double, Double) {
        switch track {
        case .menuFunk:
            return renderMenuFunk()
        case .streetPunkBrawl:
            return renderStreetPunkBrawl()
        case .bossRampage:
            return renderBossRampage()
        case .prisonChillCredits:
            return renderPrisonChillCredits()
        }
    }

    /// 108 BPM 2008 Newgrounds Slap-Bass + Auto-Wah Clavinet + Tight Funk Drum Groove
    private mutating func renderMenuFunk() -> (Double, Double) {
        let bpm = 108.0
        let stepDur = 60.0 / bpm / 4.0 // 16th note
        let totalStep = Int(musicTime / stepDur)
        let step = totalStep & 31
        let stepTime = musicTime - Double(totalStep) * stepDur
        let stepFrac = stepTime / stepDur

        // E7#9 Dorian Slap Bass pattern (MIDI notes, 0 = rest)
        let bassPattern: [Int] = [
            40, 0, 52, 40,  43, 0, 45, 47,
            40, 0, 52, 0,   50, 47, 45, 43,
            40, 0, 52, 40,  43, 0, 45, 47,
            50, 0, 50, 52,  55, 52, 47, 43
        ]
        let bassNote = bassPattern[step]
        var bassSig = 0.0
        if bassNote > 0 {
            let f = Self.midiFreq(Double(bassNote))
            Self.wrapPhase(&bassPhase, freq: f, invSR: invSampleRate)
            Self.wrapPhase(&bassSubPhase, freq: f * 2.0, invSR: invSampleRate)
            let env = exp(-stepTime * 11.5)
            let slapClick = exp(-stepTime * 85.0) * sin(bassSubPhase * Self.twoPi * 2.0)
            let fm = sin(bassSubPhase * Self.twoPi) * (0.45 + 1.4 * exp(-stepTime * 28.0))
            bassSig = (sin(bassPhase * Self.twoPi + fm) * 0.75 + slapClick * 0.35) * env * 0.34
        }

        // Auto-Wah Clavinet syncopated stabs
        let clavPattern: [Int] = [
            0, 64, 67, 0,   71, 0, 64, 67,
            0, 74, 0, 71,   67, 0, 64, 0,
            0, 64, 67, 0,   71, 0, 76, 0,
            74, 0, 71, 0,   67, 71, 74, 0
        ]
        let clavMidi = clavPattern[step]
        var clavSig = 0.0
        if clavMidi > 0 {
            let f1 = Self.midiFreq(Double(clavMidi))
            let f2 = Self.midiFreq(Double(clavMidi + 5))
            Self.wrapPhase(&chordPhase1, freq: f1, invSR: invSampleRate)
            Self.wrapPhase(&chordPhase2, freq: f2, invSR: invSampleRate)
            let p1 = chordPhase1 < 0.28 ? 1.0 : -0.45
            let p2 = chordPhase2 < 0.32 ? 0.8 : -0.4
            let raw = (p1 + p2 * 0.65) * exp(-stepTime * 14.0)
            // State-variable auto-wah filter
            let cutoff = 420.0 + 2100.0 * exp(-stepTime * 18.0)
            let fCoeff = min(0.75, 2.0 * sin(Double.pi * cutoff * invSampleRate))
            let hp = raw - wahLP - 0.28 * wahBP
            wahBP += fCoeff * hp
            wahLP += fCoeff * wahBP
            clavSig = wahBP * 0.22
        } else {
            wahBP *= 0.992
            wahLP *= 0.992
        }

        // Brass turnaround hit on steps 24 & 28
        var brassSig = 0.0
        if step == 24 || step == 28 || step == 30 {
            let root = step == 30 ? 67.0 : 64.0
            Self.wrapPhase(&leadPhase, freq: Self.midiFreq(root), invSR: invSampleRate)
            Self.wrapPhase(&chordPhase3, freq: Self.midiFreq(root + 3.0), invSR: invSampleRate)
            let saw1 = 2.0 * leadPhase - 1.0
            let saw2 = 2.0 * chordPhase3 - 1.0
            let brassEnv = min(1.0, stepTime * 90.0) * exp(-stepTime * 8.5)
            brassSig = tanh((saw1 + saw2) * 1.3) * brassEnv * 0.16
        }

        // Tight Funk Drums (Kick, Snare, 16th Hat)
        let noise = Self.nextWhiteNoise(&musicRNG)
        var drumSig = 0.0
        let subStep = step & 15
        if subStep == 0 || subStep == 6 || subStep == 10 {
            let kFreq = 52.0 + 135.0 * exp(-stepTime * 48.0)
            Self.wrapPhase(&drumPhase, freq: kFreq, invSR: invSampleRate)
            drumSig += sin(drumPhase * Self.twoPi) * exp(-stepTime * 16.0) * 0.36
        }
        if subStep == 4 || subStep == 12 {
            let sTone = sin(stepTime * Self.twoPi * 192.0) * exp(-stepTime * 28.0)
            let sSnap = noise * exp(-stepTime * 22.0)
            drumSig += (sTone * 0.45 + sSnap * 0.55) * 0.28
        }
        let hatDecay = (subStep == 2 || subStep == 14) ? 26.0 : 58.0
        let hatGain = (subStep & 1 == 0) ? 0.085 : 0.05
        let hatHP = noise * sin(stepFrac * 95.0)
        drumSig += hatHP * exp(-stepTime * hatDecay) * hatGain

        let left = bassSig + drumSig + clavSig * 0.72 + brassSig * 1.15
        let right = bassSig + drumSig + clavSig * 1.22 + brassSig * 0.85
        return (left, right)
    }

    /// 136 BPM Distorted Skate-Punk Power-Chord Guitar + Plectrum Bass + Driving Punk Kit
    private mutating func renderStreetPunkBrawl() -> (Double, Double) {
        let bpm = 136.0
        let stepDur = 60.0 / bpm / 4.0
        let totalStep = Int(musicTime / stepDur)
        let bar = (totalStep / 16) & 3
        let step = totalStep & 15
        let stepTime = musicTime - Double(totalStep) * stepDur

        // Classic 4-bar street punk progression: E5 -> G5 -> A5 -> C5/B5
        let barRoot: Double
        switch bar {
        case 0: barRoot = 40.0 // E2
        case 1: barRoot = 43.0 // G2
        case 2: barRoot = 45.0 // A2
        default: barRoot = (step < 8) ? 48.0 : 47.0 // C3 -> B2
        }

        // Power-chord rhythm guitar (root + 5th + octave) with palm-mute vs open accent
        let isAccent = (step == 0 || step == 3 || step == 6 || step == 8 || step == 11 || step == 14)
        let fRoot = Self.midiFreq(barRoot + 12.0)
        let fFifth = Self.midiFreq(barRoot + 19.0)
        let fOct = Self.midiFreq(barRoot + 24.0)
        Self.wrapPhase(&chordPhase1, freq: fRoot, invSR: invSampleRate)
        Self.wrapPhase(&chordPhase2, freq: fFifth * 1.003, invSR: invSampleRate)
        Self.wrapPhase(&chordPhase3, freq: fOct * 0.998, invSR: invSampleRate)

        let rawChord = (2.0 * chordPhase1 - 1.0) * 0.48
            + (2.0 * chordPhase2 - 1.0) * 0.36
            + (chordPhase3 < 0.5 ? 0.24 : -0.24)
        let decayRate = isAccent ? 7.5 : 22.0
        let chordEnv = exp(-stepTime * decayRate)
        let driven = tanh(rawChord * (isAccent ? 3.2 : 2.1)) * chordEnv
        // Guitar cabinet 3.2kHz lowpass
        guitarLP += 0.36 * (driven - guitarLP)
        let guitarSig = guitarLP * 0.24

        // Picked Punk Bass
        Self.wrapPhase(&bassPhase, freq: Self.midiFreq(barRoot), invSR: invSampleRate)
        let bassRaw = sin(bassPhase * Self.twoPi) + 0.35 * sin(bassPhase * Self.twoPi * 2.0)
        let bassEnv = (step & 1 == 0) ? exp(-stepTime * 10.0) : exp(-stepTime * 16.0) * 0.75
        let bassSig = tanh(bassRaw * 1.5) * bassEnv * 0.28

        // Catchy melodic punk octave lead riff
        let leadScaleOffsets: [Double] = [
            12, 12, 15, 12,  14, 12, 10, 7,
            12, 15, 17, 15,  19, 17, 15, 14
        ]
        let leadMidi = barRoot + 12.0 + leadScaleOffsets[step]
        Self.wrapPhase(&leadPhase, freq: Self.midiFreq(leadMidi), invSR: invSampleRate)
        let leadRaw = (leadPhase < 0.42 ? 0.85 : -0.85)
        let leadEnv = exp(-stepTime * 11.0)
        let leadSig = tanh(leadRaw * 1.8) * leadEnv * 0.11

        // Driving 136 BPM Punk Drum Kit
        let noise = Self.nextWhiteNoise(&musicRNG)
        var drumSig = 0.0
        if step == 0 || step == 3 || step == 8 || step == 10 {
            let kFreq = 56.0 + 145.0 * exp(-stepTime * 54.0)
            Self.wrapPhase(&drumPhase, freq: kFreq, invSR: invSampleRate)
            drumSig += sin(drumPhase * Self.twoPi) * exp(-stepTime * 18.0) * 0.35
        }
        if step == 4 || step == 12 || (bar == 3 && step == 14) {
            let sTone = sin(stepTime * Self.twoPi * 208.0) * exp(-stepTime * 30.0)
            let sWire = noise * exp(-stepTime * 19.0)
            drumSig += (sTone * 0.42 + sWire * 0.62) * 0.30
        }
        if step == 0 && (bar == 0 || bar == 2) {
            drumSig += noise * exp(-stepTime * 7.0) * 0.10
        } else if step & 1 == 0 {
            drumSig += noise * exp(-stepTime * 34.0) * 0.08
        }

        let left = bassSig + drumSig + guitarSig * 1.18 + leadSig * 0.72
        let right = bassSig + drumSig + guitarSig * 0.82 + leadSig * 1.24
        return (left, right)
    }

    /// 152 BPM Aggressive Phrygian Boss Rampage (Football Jock / Businessman / Angry Cop / City Dump Truck)
    private mutating func renderBossRampage() -> (Double, Double) {
        let bpm = 152.0
        let stepDur = 60.0 / bpm / 4.0
        let totalStep = Int(musicTime / stepDur)
        let bar = (totalStep / 16) & 3
        let step = totalStep & 15
        let stepTime = musicTime - Double(totalStep) * stepDur

        // Phrygian dominant riff: E - F - G# - A - Bb - G
        let riffOffsets: [Double] = [
            0, 0, 1, 0,   4, 0, 5, 4,
            0, 0, 1, 0,   6, 5, 4, 1
        ]
        let noteOffset = riffOffsets[step] + (bar == 3 && step >= 12 ? 3.0 : 0.0)
        let baseMidi = 40.0 + noteOffset

        // Heavy thrash dual-guitar + growl bass
        let gFreq1 = Self.midiFreq(baseMidi + 12.0)
        let gFreq2 = Self.midiFreq(baseMidi + 19.0)
        Self.wrapPhase(&chordPhase1, freq: gFreq1, invSR: invSampleRate)
        Self.wrapPhase(&chordPhase2, freq: gFreq2 * 1.005, invSR: invSampleRate)
        let sawMix = (2.0 * chordPhase1 - 1.0) * 0.58 + (2.0 * chordPhase2 - 1.0) * 0.44
        let chugEnv = exp(-stepTime * ((step & 3 == 0) ? 9.0 : 19.0))
        let thrash = tanh(sawMix * 3.8) * chugEnv
        guitarLP += 0.42 * (thrash - guitarLP)
        let guitarSig = guitarLP * 0.25

        // Sub-bass gallop
        Self.wrapPhase(&bassPhase, freq: Self.midiFreq(baseMidi), invSR: invSampleRate)
        let bassSig = tanh(sin(bassPhase * Self.twoPi) * 2.1) * exp(-stepTime * 13.0) * 0.29

        // Screaming boss synth lead
        let sirenMod = sin(musicTime * Self.twoPi * 6.5) * 0.22
        let leadMidi = 64.0 + noteOffset + sirenMod
        Self.wrapPhase(&leadPhase, freq: Self.midiFreq(leadMidi), invSR: invSampleRate)
        let leadSig = tanh((2.0 * leadPhase - 1.0) * 2.2) * exp(-stepTime * 10.5) * 0.12

        // Double-kick rampage drums
        let noise = Self.nextWhiteNoise(&musicRNG)
        var drumSig = 0.0
        if step & 1 == 0 || step == 7 || step == 15 {
            let kFreq = 58.0 + 160.0 * exp(-stepTime * 62.0)
            Self.wrapPhase(&drumPhase, freq: kFreq, invSR: invSampleRate)
            drumSig += sin(drumPhase * Self.twoPi) * exp(-stepTime * 22.0) * 0.34
        }
        if step == 4 || step == 12 || (bar == 3 && step >= 13) {
            let sTone = sin(stepTime * Self.twoPi * 220.0) * exp(-stepTime * 34.0)
            drumSig += (sTone * 0.4 + noise * exp(-stepTime * 20.0) * 0.65) * 0.31
        }
        drumSig += noise * exp(-stepTime * 30.0) * 0.075

        let left = bassSig + drumSig + guitarSig * 1.22 + leadSig * 0.78
        let right = bassSig + drumSig + guitarSig * 0.78 + leadSig * 1.22
        return (left, right)
    }

    /// 88 BPM Warm Prison Cell Nap Lounge (Rhodes Electric Piano + Walking Bass + Brushed Rimshot)
    private mutating func renderPrisonChillCredits() -> (Double, Double) {
        let bpm = 88.0
        let stepDur = 60.0 / bpm / 2.0 // 8th-note grid
        let totalStep = Int(musicTime / stepDur)
        let bar = (totalStep / 8) & 3
        let step = totalStep & 7
        let stepTime = musicTime - Double(totalStep) * stepDur

        // Warm jazz progression: Am9 -> Dm9 -> G13 -> Cmaj9
        let chords: [[Double]] = [
            [57, 60, 64, 71], // Am9
            [62, 65, 69, 76], // Dm9
            [55, 62, 65, 71], // G7
            [60, 64, 67, 74]  // Cmaj9
        ]
        let bassWalk: [[Double]] = [
            [45, 45, 48, 50, 52, 52, 50, 48],
            [50, 50, 53, 55, 57, 57, 53, 50],
            [43, 43, 47, 50, 53, 52, 50, 47],
            [48, 48, 52, 55, 57, 55, 52, 47]
        ]

        let chord = chords[bar]
        let chordHitStep = (step == 0 || step == 3 || step == 6)
        let chordAge = chordHitStep ? stepTime : (stepTime + stepDur)

        Self.wrapPhase(&chordPhase1, freq: Self.midiFreq(chord[0]), invSR: invSampleRate)
        Self.wrapPhase(&chordPhase2, freq: Self.midiFreq(chord[1]), invSR: invSampleRate)
        Self.wrapPhase(&chordPhase3, freq: Self.midiFreq(chord[2]), invSR: invSampleRate)
        Self.wrapPhase(&leadPhase, freq: Self.midiFreq(chord[3]), invSR: invSampleRate)

        let tine = sin(leadPhase * Self.twoPi * 3.0) * exp(-chordAge * 14.0) * 0.18
        let rhodesRaw = (
            sin(chordPhase1 * Self.twoPi) * 0.32 +
            sin(chordPhase2 * Self.twoPi) * 0.26 +
            sin(chordPhase3 * Self.twoPi) * 0.24 +
            sin(leadPhase * Self.twoPi + tine) * 0.24
        ) * exp(-chordAge * 2.6)

        let tremoloL = 0.82 + 0.18 * sin(musicTime * Self.twoPi * 3.2)
        let tremoloR = 0.82 - 0.18 * sin(musicTime * Self.twoPi * 3.2)

        // Upright walking bass
        let bMidi = bassWalk[bar][step]
        Self.wrapPhase(&bassPhase, freq: Self.midiFreq(bMidi), invSR: invSampleRate)
        let bassSig = (sin(bassPhase * Self.twoPi) * 0.82 + sin(bassPhase * Self.twoPi * 2.0) * 0.18)
            * exp(-stepTime * 5.2) * 0.28

        // Soft brushed drums
        let noise = Self.nextWhiteNoise(&musicRNG)
        var drumSig = 0.0
        if step == 0 || step == 5 {
            let kFreq = 48.0 + 75.0 * exp(-stepTime * 36.0)
            Self.wrapPhase(&drumPhase, freq: kFreq, invSR: invSampleRate)
            drumSig += sin(drumPhase * Self.twoPi) * exp(-stepTime * 14.0) * 0.22
        }
        if step == 2 || step == 6 {
            let rim = sin(stepTime * Self.twoPi * 860.0) * exp(-stepTime * 65.0)
            drumSig += (rim * 0.45 + noise * exp(-stepTime * 38.0) * 0.30) * 0.18
        }
        drumSig += noise * exp(-stepTime * 22.0) * 0.045

        let left = bassSig + drumSig + rhodesRaw * 0.30 * tremoloL
        let right = bassSig + drumSig + rhodesRaw * 0.30 * tremoloR
        return (left, right)
    }

    // MARK: - Full 26 Cartoon Brawl & Bodily Combo Sound Effects

    private mutating func renderSFXVoice(at index: Int) -> (Double, Double) {
        let t = voices[index].age
        let dur = max(0.01, voices[index].duration)
        let progress = min(1.0, t / dur)
        let noise = Self.nextWhiteNoise(&voices[index].rng)
        var mono = 0.0

        switch voices[index].event {
        case .uiClick:
            let freq = 920.0 - 420.0 * progress
            Self.wrapPhase(&voices[index].phase1, freq: freq, invSR: invSampleRate)
            mono = sin(voices[index].phase1 * Self.twoPi) * exp(-t * 42.0) * 0.42

        case .uiConfirm:
            let noteMidi: Double = t < 0.09 ? 64.0 : (t < 0.18 ? 68.0 : 71.0)
            let localT = fmod(t, 0.09)
            Self.wrapPhase(&voices[index].phase1, freq: Self.midiFreq(noteMidi), invSR: invSampleRate)
            Self.wrapPhase(&voices[index].phase2, freq: Self.midiFreq(noteMidi + 12.0), invSR: invSampleRate)
            let tone = sin(voices[index].phase1 * Self.twoPi) * 0.65
                + (voices[index].phase2 < 0.5 ? 0.25 : -0.25)
            mono = tone * exp(-localT * 12.0) * (1.0 - 0.3 * progress) * 0.42

        case .passwordError:
            let freq = t < 0.16 ? 155.0 : 116.0
            Self.wrapPhase(&voices[index].phase1, freq: freq, invSR: invSampleRate)
            let buzz = 2.0 * voices[index].phase1 - 1.0
            mono = tanh(buzz * 2.4) * exp(-fmod(t, 0.17) * 9.0) * 0.38

        case .punchLight:
            let thudFreq = 190.0 * exp(-t * 24.0) + 58.0
            Self.wrapPhase(&voices[index].phase1, freq: thudFreq, invSR: invSampleRate)
            let snap = noise * exp(-t * 45.0) * 0.55
            let thud = sin(voices[index].phase1 * Self.twoPi) * exp(-t * 24.0) * 0.65
            mono = (thud + snap) * 0.48

        case .punchHeavy:
            let thudFreq = 240.0 * exp(-t * 20.0) + 46.0
            Self.wrapPhase(&voices[index].phase1, freq: thudFreq, invSR: invSampleRate)
            let crack = noise * exp(-t * 30.0) * 0.65
            let body = tanh(sin(voices[index].phase1 * Self.twoPi) * 1.9) * exp(-t * 15.0) * 0.80
            mono = (body + crack) * 0.54

        case .bellySlam:
            // Comedic rubbery gut bounce + heavy sub-thump
            let wobble = sin(t * Self.twoPi * 26.0) * 28.0 * exp(-t * 8.0)
            let freq = 95.0 + 130.0 * exp(-t * 18.0) + wobble
            Self.wrapPhase(&voices[index].phase1, freq: max(35.0, freq), invSR: invSampleRate)
            let gut = tanh(sin(voices[index].phase1 * Self.twoPi) * 2.1) * exp(-t * 10.5)
            let slap = noise * exp(-t * 36.0) * 0.42
            mono = (gut * 0.82 + slap) * 0.55

        case .kickLight:
            let whipFreq = 420.0 * exp(-t * 22.0) + 85.0
            Self.wrapPhase(&voices[index].phase1, freq: whipFreq, invSR: invSampleRate)
            voices[index].lpState += 0.32 * (noise - voices[index].lpState)
            mono = (sin(voices[index].phase1 * Self.twoPi) * 0.58 + voices[index].lpState * 0.62)
                * exp(-t * 20.0) * 0.48

        case .headbuttCrack:
            // Hollow skull/coconut knock + comic ring
            Self.wrapPhase(&voices[index].phase1, freq: 345.0 * exp(-t * 6.0), invSR: invSampleRate)
            Self.wrapPhase(&voices[index].phase2, freq: 690.0 * exp(-t * 9.0), invSR: invSampleRate)
            let skull = sin(voices[index].phase1 * Self.twoPi) * 0.65
                + sin(voices[index].phase2 * Self.twoPi) * 0.35
            let impact = noise * exp(-t * 50.0) * 0.55
            mono = (skull * exp(-t * 16.0) + impact) * 0.52

        case .muleKickLaunch:
            let sweep = t < 0.08 ? (220.0 + t * 2400.0) : (165.0 * exp(-(t - 0.08) * 16.0) + 52.0)
            Self.wrapPhase(&voices[index].phase1, freq: sweep, invSR: invSampleRate)
            let smack = t >= 0.07 ? noise * exp(-(t - 0.07) * 26.0) * 0.6 : 0.0
            mono = (tanh(sin(voices[index].phase1 * Self.twoPi) * 1.7) * exp(-t * 11.0) + smack) * 0.52

        case .slideKickWhoosh:
            // Asphalt shoe scrape bandpass sweep + trip thud
            let cutoff = 1800.0 - 1250.0 * progress
            let f = min(0.75, 2.0 * sin(Double.pi * cutoff * invSampleRate))
            let hp = noise - voices[index].lpState - 0.35 * voices[index].bpState
            voices[index].bpState += f * hp
            voices[index].lpState += f * voices[index].bpState
            Self.wrapPhase(&voices[index].phase1, freq: 110.0 * exp(-t * 9.0) + 45.0, invSR: invSampleRate)
            let thud = sin(voices[index].phase1 * Self.twoPi) * exp(-t * 14.0) * 0.45
            mono = (voices[index].bpState * exp(-t * 7.5) * 0.68 + thud) * 0.50

        case .propPickup:
            let freq = 280.0 + 520.0 * progress
            Self.wrapPhase(&voices[index].phase1, freq: freq, invSR: invSampleRate)
            mono = (sin(voices[index].phase1 * Self.twoPi) * 0.7 + noise * 0.25) * exp(-t * 18.0) * 0.40

        case .trashCanClang:
            // Authentic galvanized steel trash-can modal resonances
            Self.wrapPhase(&voices[index].phase1, freq: 242.0, invSR: invSampleRate)
            Self.wrapPhase(&voices[index].phase2, freq: 389.0, invSR: invSampleRate)
            Self.wrapPhase(&voices[index].phase3, freq: 618.0, invSR: invSampleRate)
            let fm = sin(voices[index].phase3 * Self.twoPi) * 1.6 * exp(-t * 12.0)
            let modes = sin(voices[index].phase1 * Self.twoPi + fm) * 0.48
                + sin(voices[index].phase2 * Self.twoPi - fm * 0.7) * 0.34
                + sin(voices[index].phase3 * Self.twoPi * 1.43) * exp(-t * 18.0) * 0.28
            let dent = noise * exp(-t * 38.0) * 0.52
            mono = (modes * exp(-t * 6.8) + dent) * 0.55

        case .bottleShatter:
            // Initial glass crack + cascading high-frequency crystal shards
            let grainIdx = Int(t * 58.0)
            let grainT = t * 58.0 - Double(grainIdx)
            let shardFreq = 2200.0 + Double((grainIdx * 733) % 3900)
            Self.wrapPhase(&voices[index].phase1, freq: shardFreq, invSR: invSampleRate)
            let shardEnv = exp(-grainT * 5.5) * exp(-t * 7.2)
            let crack = noise * exp(-t * 28.0) * 0.65
            mono = (sin(voices[index].phase1 * Self.twoPi) * shardEnv * 0.58 + crack) * 0.52

        case .comboSpit:
            // Cartoon "hwk-PTOOEY!" windup + wet droplet pitch drop
            if t < 0.08 {
                let f = 320.0 + t * 4200.0
                Self.wrapPhase(&voices[index].phase1, freq: f, invSR: invSampleRate)
                mono = (noise * 0.45 + sin(voices[index].phase1 * Self.twoPi) * 0.55) * 0.42
            } else {
                let dt = t - 0.08
                let f = 1350.0 * exp(-dt * 16.0) + 240.0
                Self.wrapPhase(&voices[index].phase1, freq: f, invSR: invSampleRate)
                mono = sin(voices[index].phase1 * Self.twoPi) * exp(-dt * 14.0) * 0.52
            }

        case .comboSnot:
            // Nasal snort + twin wet squelch pops
            let popTime = t < 0.14 ? t : (t - 0.14)
            let popFreq = 680.0 * exp(-popTime * 19.0) + 165.0 + sin(t * 190.0) * 45.0
            Self.wrapPhase(&voices[index].phase1, freq: popFreq, invSR: invSampleRate)
            let squelch = tanh(sin(voices[index].phase1 * Self.twoPi) * 1.9 + noise * 0.35)
            mono = squelch * exp(-popTime * 13.0) * 0.48

        case .comboBelch:
            // Deep guttural vocal-fold sawtooth through vowel formant resonator ("BUUURRRP!")
            let vibrato = sin(t * Self.twoPi * 23.0) * 9.0
            let glottalFreq = 78.0 - 16.0 * progress + vibrato
            Self.wrapPhase(&voices[index].phase1, freq: max(45.0, glottalFreq), invSR: invSampleRate)
            let glottal = tanh((2.0 * voices[index].phase1 - 1.0) * 2.8) + noise * 0.16
            let formantCutoff = 540.0 + 380.0 * sin(progress * Double.pi)
            let fc = min(0.70, 2.0 * sin(Double.pi * formantCutoff * invSampleRate))
            let hp = glottal - voices[index].lpState - 0.22 * voices[index].bpState
            voices[index].bpState += fc * hp
            voices[index].lpState += fc * voices[index].bpState
            let env = min(1.0, t * 28.0) * exp(-max(0.0, t - 0.22) * 6.5)
            mono = (voices[index].bpState * 0.72 + glottal * 0.28) * env * 0.52

        case .comboFart:
            // Comedic brassy flutter ("pfffrrrt!")
            let flutter = 1.0 + 0.55 * sin(t * Self.twoPi * 34.0)
            let baseF = (98.0 - 38.0 * progress) * (1.0 + 0.08 * sin(t * 140.0))
            Self.wrapPhase(&voices[index].phase1, freq: max(40.0, baseF), invSR: invSampleRate)
            let buzz = tanh((2.0 * voices[index].phase1 - 1.0) * 2.6) * flutter
            let airy = noise * 0.32 * flutter
            let env = min(1.0, t * 35.0) * exp(-max(0.0, t - 0.16) * 6.8)
            mono = (buzz * 0.72 + airy) * env * 0.50

        case .comboVomit:
            // Gag heave rise + bubbling wet torrent cascade
            let bubbleMod = sin(t * Self.twoPi * 19.0) * 180.0 + sin(t * Self.twoPi * 43.0) * 95.0
            let baseFreq = t < 0.16 ? (140.0 + t * 900.0) : (210.0 - 60.0 * progress)
            Self.wrapPhase(&voices[index].phase1, freq: max(65.0, baseFreq), invSR: invSampleRate)
            let vocal = tanh((2.0 * voices[index].phase1 - 1.0) * 2.2)
            let cutoff = max(260.0, 780.0 + bubbleMod)
            let fc = min(0.75, 2.0 * sin(Double.pi * cutoff * invSampleRate))
            let hp = (noise * 0.75 + vocal * 0.55) - voices[index].lpState - 0.26 * voices[index].bpState
            voices[index].bpState += fc * hp
            voices[index].lpState += fc * voices[index].bpState
            let env = min(1.0, t * 24.0) * (1.0 - 0.75 * pow(progress, 2.2))
            mono = (voices[index].bpState * 0.78 + vocal * 0.25) * env * 0.50

        case .comboPoopBlast:
            // Massive comical sub-bass shockwave + wet bubbling blast
            let subFreq = 115.0 * exp(-t * 5.2) + 42.0 + sin(t * Self.twoPi * 29.0) * 14.0
            Self.wrapPhase(&voices[index].phase1, freq: max(32.0, subFreq), invSR: invSampleRate)
            let rumble = tanh(sin(voices[index].phase1 * Self.twoPi) * 2.6)
            let splatCutoff = 480.0 + 340.0 * abs(sin(t * 37.0))
            let fc = min(0.72, 2.0 * sin(Double.pi * splatCutoff * invSampleRate))
            voices[index].lpState += fc * (noise - voices[index].lpState)
            let env = min(1.0, t * 32.0) * exp(-max(0.0, t - 0.18) * 4.4)
            mono = (rumble * 0.62 + voices[index].lpState * 0.58) * env * 0.55

        case .comboUnlockedJingle:
            // Triumphant 4-note street-funk fanfare (C5 - E5 - G5 - C6)
            let notes: [Double] = [72, 76, 79, 84]
            let idx = min(3, Int(t / 0.12))
            let localT = t - Double(idx) * 0.12
            let midi = notes[idx]
            Self.wrapPhase(&voices[index].phase1, freq: Self.midiFreq(midi), invSR: invSampleRate)
            Self.wrapPhase(&voices[index].phase2, freq: Self.midiFreq(midi - 12.0), invSR: invSampleRate)
            let lead = (2.0 * voices[index].phase1 - 1.0) * 0.45 + sin(voices[index].phase2 * Self.twoPi) * 0.55
            let env = exp(-localT * (idx == 3 ? 4.5 : 10.0))
            mono = tanh(lead * 1.6) * env * 0.44

        case .truckHorn:
            // Dual-tone diesel air horn (D#4 311Hz + F#4 370Hz) with two urgent blasts
            let blastGate = (t < 0.22 || t > 0.28) ? 1.0 : 0.12
            Self.wrapPhase(&voices[index].phase1, freq: 311.13, invSR: invSampleRate)
            Self.wrapPhase(&voices[index].phase2, freq: 369.99, invSR: invSampleRate)
            let horn = (2.0 * voices[index].phase1 - 1.0) * 0.52
                + (2.0 * voices[index].phase2 - 1.0) * 0.48
            let env = min(1.0, t * 40.0) * exp(-max(0.0, t - 0.42) * 10.0) * blastGate
            mono = tanh(horn * 2.1) * env * 0.46

        case .truckExplosion:
            // Multi-stage vehicle explosion: initial crack + fireball lowpass roar + metallic shrapnel
            Self.wrapPhase(&voices[index].phase1, freq: 88.0 * exp(-t * 3.8) + 30.0, invSR: invSampleRate)
            Self.wrapPhase(&voices[index].phase2, freq: 312.0, invSR: invSampleRate)
            let cutoff = 2400.0 * exp(-t * 3.4) + 180.0
            let fc = min(0.80, 2.0 * sin(Double.pi * cutoff * invSampleRate))
            voices[index].lpState += fc * (noise - voices[index].lpState)
            let subBoom = tanh(sin(voices[index].phase1 * Self.twoPi) * 2.5) * exp(-t * 3.2)
            let clatter = sin(voices[index].phase2 * Self.twoPi * 1.7) * exp(-fmod(t, 0.13) * 18.0) * 0.22
            mono = (voices[index].lpState * 0.65 + subBoom * 0.55 + clatter) * exp(-t * 2.4) * 0.58

        case .policeSiren:
            // Classic American wailing police cruiser siren
            let sirenFreq = 860.0 + 320.0 * sin(t * Self.twoPi * 2.4)
            Self.wrapPhase(&voices[index].phase1, freq: sirenFreq, invSR: invSampleRate)
            let wave = sin(voices[index].phase1 * Self.twoPi) + 0.28 * sin(voices[index].phase1 * Self.twoPi * 2.0)
            let env = min(1.0, t * 25.0) * (1.0 - 0.35 * progress)
            mono = wave * env * 0.36

        case .checkpointFanfare:
            // Upbeat street rock power-arpeggio (E4 - G#4 - B4 - E5)
            let notes: [Double] = [64, 68, 71, 76]
            let idx = min(3, Int(t / 0.13))
            let localT = t - Double(idx) * 0.13
            let midi = notes[idx]
            Self.wrapPhase(&voices[index].phase1, freq: Self.midiFreq(midi), invSR: invSampleRate)
            Self.wrapPhase(&voices[index].phase2, freq: Self.midiFreq(midi + 7.0), invSR: invSampleRate)
            let chord = (2.0 * voices[index].phase1 - 1.0) * 0.55
                + (2.0 * voices[index].phase2 - 1.0) * 0.38
            mono = tanh(chord * 1.9) * exp(-localT * (idx == 3 ? 4.2 : 9.5)) * 0.44

        case .playerHurt:
            // Gruff Hobo "UGH!" formant grunt + punch thud
            let gruntFreq = 132.0 - 34.0 * progress
            Self.wrapPhase(&voices[index].phase1, freq: gruntFreq, invSR: invSampleRate)
            let glottal = tanh((2.0 * voices[index].phase1 - 1.0) * 2.4)
            voices[index].lpState += 0.24 * (glottal - voices[index].lpState)
            let hit = noise * exp(-t * 36.0) * 0.45
            mono = (voices[index].lpState * 0.78 + hit) * exp(-t * 9.0) * 0.52

        case .gameOverPop:
            // Rising steam-kettle pressure whistle -> cartoon head POP -> sad trombone descend
            if t < 0.22 {
                let whistleF = 440.0 + t * 3200.0
                Self.wrapPhase(&voices[index].phase1, freq: whistleF, invSR: invSampleRate)
                mono = sin(voices[index].phase1 * Self.twoPi) * 0.42
            } else if t < 0.34 {
                let popT = t - 0.22
                Self.wrapPhase(&voices[index].phase1, freq: 180.0 * exp(-popT * 22.0) + 45.0, invSR: invSampleRate)
                mono = (noise * 0.65 + sin(voices[index].phase1 * Self.twoPi) * 0.75) * exp(-popT * 14.0) * 0.58
            } else {
                let sadT = t - 0.34
                let stepIdx = min(3, Int(sadT / 0.13))
                let notes: [Double] = [62, 61, 60, 59]
                let bend = stepIdx == 3 ? -1.4 * min(1.0, (sadT - 0.39) * 4.0) : 0.0
                Self.wrapPhase(&voices[index].phase1, freq: Self.midiFreq(notes[stepIdx] + bend), invSR: invSampleRate)
                let brass = tanh((2.0 * voices[index].phase1 - 1.0) * 1.8)
                mono = brass * exp(-max(0.0, sadT - 0.40) * 7.0) * 0.42
            }
        }

        let pan = voices[index].pan
        let gainL = sqrt(0.5 * (1.0 - pan))
        let gainR = sqrt(0.5 * (1.0 + pan))
        return (mono * gainL, mono * gainR)
    }
}
