import Foundation
import AVFoundation
import PvZ2Core

public enum MusicThemeID: String, CaseIterable, Sendable {
    case worldMap
    case ancientEgypt
    case pirateSeas
    case wildWest
    case kongfuWorld
    case farFuture
    case darkAges
    case zombossBattle
}

public struct AudioDiagnosticsReport: Codable, Sendable, Equatable {
    public let sampleRate: Double
    public let themesVerified: Int
    public let cuesVerified: Int
    public let maxPeakAmplitude: Float
    public let clippedSamples: Int
    public let nonZeroThemes: [String]
}

/// Real-time procedural DSP synthesizer for all 6 PvZ 2 Eras + World Map + Zomboss Battle + 27 SFX cues.
/// Strictly silent when `headlessSilentMode == true` (never starts AVAudioEngine or touches speakers during tests/CLI).
public final class EraAudioSynthesizer: @unchecked Sendable {
    public let sampleRate: Double = 48_000.0
    public let headlessSilentMode: Bool
    public var isMuted: Bool = false

    private let lock = NSLock()
    private var currentTheme: MusicThemeID = .worldMap
    private var musicPhaseSample: UInt64 = 0
    private var lfsr: UInt32 = 0xACE1_2026

    private struct ActiveVoice {
        var freqStart: Double
        var freqEnd: Double
        var phase: Double = 0
        var elapsed: Double = 0
        var duration: Double
        var gain: Double
        var waveform: Int // 0=sine, 1=triangle, 2=saw, 3=noise, 4=reed/accordion, 5=plucked
    }

    private var sfxVoices: [ActiveVoice] = []
    private var audioEngine: AVAudioEngine?
    private var sourceNode: AVAudioSourceNode?

    public init(headlessSilentMode: Bool = false) {
        self.headlessSilentMode = headlessSilentMode
        if !headlessSilentMode {
            setupLiveEngine()
        }
    }

    deinit {
        stop()
    }

    private func setupLiveEngine() {
        let engine = AVAudioEngine()
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2) else { return }

        let node = AVAudioSourceNode(format: format) { [weak self] _, _, frameCount, audioBufferList -> OSStatus in
            guard let self else { return noErr }
            let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let count = Int(frameCount)
            guard abl.count >= 2,
                  let left = abl[0].mData?.assumingMemoryBound(to: Float.self),
                  let right = abl[1].mData?.assumingMemoryBound(to: Float.self) else {
                return noErr
            }
            self.renderFrames(left: left, right: right, frameCount: count)
            return noErr
        }

        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = 0.55
        do {
            try engine.start()
            self.audioEngine = engine
            self.sourceNode = node
        } catch {
            // Gracefully stay silent if no audio hardware present
        }
    }

    public func stop() {
        audioEngine?.stop()
        audioEngine = nil
        sourceNode = nil
    }

    public func setTheme(_ theme: MusicThemeID) {
        lock.lock()
        if currentTheme != theme {
            currentTheme = theme
        }
        lock.unlock()
    }

    public func setThemeForEngine(_ game: GameEngine) {
        if game.screen == .worldMap || game.screen == .seedSelection {
            setTheme(.worldMap)
            return
        }
        if game.stage.isBossStage {
            setTheme(.zombossBattle)
            return
        }
        switch game.stage.era {
        case .ancientEgypt: setTheme(.ancientEgypt)
        case .pirateSeas: setTheme(.pirateSeas)
        case .wildWest: setTheme(.wildWest)
        case .kongfuWorld: setTheme(.kongfuWorld)
        case .farFuture: setTheme(.farFuture)
        case .darkAges: setTheme(.darkAges)
        }
    }

    public func trigger(_ cue: AudioCue) {
        lock.lock()
        defer { lock.unlock() }
        if sfxVoices.count > 20 {
            sfxVoices.removeFirst(sfxVoices.count - 20)
        }

        switch cue {
        case .buttonClick:
            sfxVoices.append(ActiveVoice(freqStart: 660, freqEnd: 880, duration: 0.06, gain: 0.16, waveform: 1))
        case .plantPlaced:
            sfxVoices.append(ActiveVoice(freqStart: 280, freqEnd: 460, duration: 0.11, gain: 0.22, waveform: 5))
        case .digPlant:
            sfxVoices.append(ActiveVoice(freqStart: 380, freqEnd: 170, duration: 0.12, gain: 0.20, waveform: 3))
        case .sunCollected:
            sfxVoices.append(ActiveVoice(freqStart: 587.3, freqEnd: 1174.6, duration: 0.18, gain: 0.22, waveform: 0))
        case .coinCollected:
            sfxVoices.append(ActiveVoice(freqStart: 987.7, freqEnd: 1318.5, duration: 0.16, gain: 0.20, waveform: 1))
        case .plantFoodGain:
            sfxVoices.append(ActiveVoice(freqStart: 523.25, freqEnd: 1046.5, duration: 0.28, gain: 0.26, waveform: 4))
        case .plantFoodBurst, .powerTileCascade:
            sfxVoices.append(ActiveVoice(freqStart: 220, freqEnd: 880, duration: 0.42, gain: 0.30, waveform: 2))
            sfxVoices.append(ActiveVoice(freqStart: 440, freqEnd: 1320, duration: 0.38, gain: 0.22, waveform: 1))
        case .peaShot:
            sfxVoices.append(ActiveVoice(freqStart: 420, freqEnd: 240, duration: 0.065, gain: 0.14, waveform: 1))
        case .heavyCannon:
            sfxVoices.append(ActiveVoice(freqStart: 150, freqEnd: 48, duration: 0.28, gain: 0.32, waveform: 2))
            sfxVoices.append(ActiveVoice(freqStart: 200, freqEnd: 80, duration: 0.20, gain: 0.22, waveform: 3))
        case .laserBeam:
            sfxVoices.append(ActiveVoice(freqStart: 1280, freqEnd: 340, duration: 0.22, gain: 0.24, waveform: 2))
        case .flameBreath:
            sfxVoices.append(ActiveVoice(freqStart: 320, freqEnd: 140, duration: 0.26, gain: 0.24, waveform: 3))
        case .lightningArc, .powerZap:
            sfxVoices.append(ActiveVoice(freqStart: 1450, freqEnd: 620, duration: 0.16, gain: 0.22, waveform: 2))
        case .explosion, .tacticalCuke:
            sfxVoices.append(ActiveVoice(freqStart: 120, freqEnd: 32, duration: 0.55, gain: 0.36, waveform: 3))
            sfxVoices.append(ActiveVoice(freqStart: 180, freqEnd: 45, duration: 0.48, gain: 0.28, waveform: 2))
        case .freezeChill, .powerSnow:
            sfxVoices.append(ActiveVoice(freqStart: 1600, freqEnd: 960, duration: 0.22, gain: 0.18, waveform: 0))
        case .jesterReflect:
            sfxVoices.append(ActiveVoice(freqStart: 920, freqEnd: 1480, duration: 0.12, gain: 0.22, waveform: 4))
        case .wizardSheep:
            sfxVoices.append(ActiveVoice(freqStart: 480, freqEnd: 340, duration: 0.25, gain: 0.22, waveform: 4))
        case .minecartSlide:
            sfxVoices.append(ActiveVoice(freqStart: 240, freqEnd: 310, duration: 0.10, gain: 0.16, waveform: 2))
        case .waterSplash:
            sfxVoices.append(ActiveVoice(freqStart: 460, freqEnd: 120, duration: 0.28, gain: 0.24, waveform: 3))
        case .powerToss:
            sfxVoices.append(ActiveVoice(freqStart: 260, freqEnd: 780, duration: 0.18, gain: 0.22, waveform: 1))
        case .zombieGroan:
            sfxVoices.append(ActiveVoice(freqStart: 135, freqEnd: 108, duration: 0.20, gain: 0.12, waveform: 4))
        case .bossWarning:
            sfxVoices.append(ActiveVoice(freqStart: 196, freqEnd: 185, duration: 0.45, gain: 0.28, waveform: 2))
        case .victoryFanfare:
            sfxVoices.append(ActiveVoice(freqStart: 523.25, freqEnd: 783.99, duration: 0.48, gain: 0.28, waveform: 4))
        case .defeatStinger:
            sfxVoices.append(ActiveVoice(freqStart: 293.66, freqEnd: 146.83, duration: 0.55, gain: 0.28, waveform: 2))
        }
    }

    /// Offline pure-memory render used by audio diagnostics & unit tests (never touches CoreAudio output hardware).
    public func renderOfflineDiagnostics() -> AudioDiagnosticsReport {
        var maxPeak: Float = 0
        var clipped = 0
        var nonZeroThemes: [String] = []
        let frames = 4096
        var left = [Float](repeating: 0, count: frames)
        var right = [Float](repeating: 0, count: frames)

        for theme in MusicThemeID.allCases {
            setTheme(theme)
            renderFrames(left: &left, right: &right, frameCount: frames)
            var energy: Float = 0
            for i in 0..<frames {
                let p = max(abs(left[i]), abs(right[i]))
                energy += p
                maxPeak = max(maxPeak, p)
                if p > 1.0001 { clipped += 1 }
            }
            if energy > 1.0 {
                nonZeroThemes.append(theme.rawValue)
            }
        }

        let allCues: [AudioCue] = [
            .buttonClick, .plantPlaced, .digPlant, .sunCollected, .coinCollected,
            .plantFoodGain, .plantFoodBurst, .powerTileCascade, .peaShot, .heavyCannon,
            .laserBeam, .flameBreath, .lightningArc, .explosion, .freezeChill,
            .jesterReflect, .wizardSheep, .minecartSlide, .waterSplash, .powerToss,
            .powerZap, .powerSnow, .tacticalCuke, .zombieGroan, .bossWarning,
            .victoryFanfare, .defeatStinger
        ]
        for cue in allCues {
            trigger(cue)
            renderFrames(left: &left, right: &right, frameCount: 1024)
            for i in 0..<1024 {
                let p = max(abs(left[i]), abs(right[i]))
                maxPeak = max(maxPeak, p)
                if p > 1.0001 { clipped += 1 }
            }
        }

        return AudioDiagnosticsReport(
            sampleRate: sampleRate,
            themesVerified: nonZeroThemes.count,
            cuesVerified: allCues.count,
            maxPeakAmplitude: maxPeak,
            clippedSamples: clipped,
            nonZeroThemes: nonZeroThemes
        )
    }

    public func renderFrames(left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>, frameCount: Int) {
        lock.lock()
        defer { lock.unlock() }

        if isMuted {
            for i in 0..<frameCount {
                left[i] = 0
                right[i] = 0
            }
            return
        }

        let invSR = 1.0 / sampleRate
        let theme = currentTheme

        for i in 0..<frameCount {
            let t = Double(musicPhaseSample) * invSR
            musicPhaseSample &+= 1

            let (bgmL, bgmR) = synthesizeEraMusicSample(theme: theme, t: t)

            var sfxMix = 0.0
            var vIdx = 0
            while vIdx < sfxVoices.count {
                var v = sfxVoices[vIdx]
                let progress = v.elapsed / max(0.001, v.duration)
                if progress >= 1.0 {
                    sfxVoices.remove(at: vIdx)
                    continue
                }
                let freq = v.freqStart + (v.freqEnd - v.freqStart) * progress
                v.phase += freq * invSR
                if v.phase >= 1.0 { v.phase -= floor(v.phase) }
                let env = sin(min(1.0, progress * 12.0) * .pi * 0.5) * (1.0 - progress)
                sfxMix += sampleWaveform(v.waveform, phase: v.phase) * v.gain * env
                v.elapsed += invSR
                sfxVoices[vIdx] = v
                vIdx += 1
            }

            // Soft tanh limiter guarantees zero clipping (< 0.95)
            let rawL = bgmL + sfxMix
            let rawR = bgmR + sfxMix
            left[i] = Float(tanh(rawL) * 0.92)
            right[i] = Float(tanh(rawR) * 0.92)
        }
    }

    private func synthesizeEraMusicSample(theme: MusicThemeID, t: Double) -> (Double, Double) {
        let bpm: Double
        let leadScale: [Int]
        let bassScale: [Int]
        let leadWave: Int

        switch theme {
        case .worldMap:
            bpm = 108
            leadScale = [60, 64, 67, 71, 72, 71, 67, 64, 62, 65, 69, 72, 74, 72, 69, 65]
            bassScale = [48, 48, 55, 55, 50, 50, 53, 55]
            leadWave = 0 // celesta bell
        case .ancientEgypt:
            // E Phrygian Dominant: E F G# A B C D (authentic Ancient Egypt Oud + Darbuka!)
            bpm = 116
            leadScale = [64, 65, 68, 69, 71, 69, 68, 65, 64, 71, 72, 71, 69, 68, 65, 64]
            bassScale = [40, 40, 47, 40, 41, 41, 45, 47]
            leadWave = 5 // plucked Oud
        case .pirateSeas:
            // D Dorian Sea Shanty Accordion!
            bpm = 132
            leadScale = [62, 65, 69, 74, 72, 69, 67, 65, 62, 64, 65, 69, 67, 64, 62, 62]
            bassScale = [38, 45, 38, 45, 43, 45, 38, 38]
            leadWave = 4 // accordion reed
        case .wildWest:
            // G Country Blues Harmonica + Saloon Honky-Tonk!
            bpm = 124
            leadScale = [67, 70, 71, 74, 76, 74, 71, 67, 69, 71, 74, 71, 67, 64, 62, 67]
            bassScale = [43, 47, 50, 47, 48, 52, 43, 50]
            leadWave = 4 // harmonica reed
        case .kongfuWorld:
            // Chinese Pentatonic (Gong-Shang-Jue-Zhi-Yu) Guzheng + Bamboo Flute!
            bpm = 122
            leadScale = [69, 72, 74, 76, 79, 76, 74, 72, 69, 67, 64, 67, 69, 74, 72, 69]
            bassScale = [45, 45, 52, 45, 43, 43, 48, 45]
            leadWave = 5 // plucked Guzheng
        case .farFuture:
            // Futuristic Synthwave Arpeggio!
            bpm = 136
            leadScale = [60, 63, 67, 72, 75, 72, 67, 63, 58, 62, 65, 70, 74, 70, 65, 62]
            bassScale = [36, 36, 48, 36, 34, 34, 46, 39]
            leadWave = 2 // crisp synth saw
        case .darkAges:
            // Baroque Minor Harpsichord Nocturne!
            bpm = 112
            leadScale = [69, 72, 76, 75, 76, 72, 69, 68, 69, 71, 72, 74, 72, 71, 68, 69]
            bassScale = [45, 52, 48, 45, 41, 48, 40, 45]
            leadWave = 5 // harpsichord
        case .zombossBattle:
            // Intense Chromatic Boss Rush!
            bpm = 152
            leadScale = [62, 63, 62, 68, 67, 65, 63, 62, 65, 66, 65, 71, 70, 68, 67, 61]
            bassScale = [38, 38, 39, 38, 44, 43, 41, 37]
            leadWave = 2
        }

        let stepDur = 60.0 / bpm * 0.5
        let stepFloat = t / stepDur
        let stepIdx = Int(floor(stepFloat))
        let stepFrac = stepFloat - floor(stepFloat)

        let midiLead = leadScale[stepIdx % leadScale.count]
        let midiBass = bassScale[(stepIdx / 2) % bassScale.count]
        let leadFreq = 440.0 * pow(2.0, Double(midiLead - 69) / 12.0)
        let bassFreq = 440.0 * pow(2.0, Double(midiBass - 69) / 12.0)

        let leadEnv = exp(-stepFrac * 3.4) * min(1.0, stepFrac * 35.0)
        let bassEnv = exp(-stepFrac * 2.1)

        let leadPhase = (t * leadFreq).truncatingRemainder(dividingBy: 1.0)
        let bassPhase = (t * bassFreq).truncatingRemainder(dividingBy: 1.0)

        let leadVal = sampleWaveform(leadWave, phase: leadPhase) * leadEnv * 0.16
        let bassVal = sampleWaveform(1, phase: bassPhase) * bassEnv * 0.15

        // Gentle rhythmic percussion pulse
        var drum = 0.0
        if stepIdx % 2 == 0 && stepFrac < 0.18 {
            let kickEnv = 1.0 - stepFrac / 0.18
            drum = sin(2.0 * .pi * 68.0 * stepFrac) * kickEnv * 0.11
        }
        return (leadVal * 1.08 + bassVal + drum, leadVal * 0.92 + bassVal + drum)
    }

    private func sampleWaveform(_ kind: Int, phase: Double) -> Double {
        switch kind {
        case 0: // Sine + octave chime
            return 0.8 * sin(2.0 * .pi * phase) + 0.2 * sin(4.0 * .pi * phase)
        case 1: // Warm Triangle
            return 1.0 - 4.0 * abs(phase - 0.5)
        case 2: // Band-softened Sawtooth
            return 0.65 * (2.0 * phase - 1.0) + 0.35 * sin(2.0 * .pi * phase)
        case 3: // Deterministic LFSR Noise
            let bit = ((lfsr >> 0) ^ (lfsr >> 2) ^ (lfsr >> 3) ^ (lfsr >> 5)) & 1
            lfsr = (lfsr >> 1) | (bit << 15)
            return Double(Int(lfsr & 0xFF) - 128) / 128.0
        case 4: // Accordion / Harmonica Reed (odd + musette detuned harmonics)
            return 0.55 * sin(2.0 * .pi * phase) + 0.30 * sin(6.0 * .pi * phase) + 0.15 * sin(10.0 * .pi * phase)
        default: // Plucked Oud / Guzheng / Harpsichord rich harmonics
            return 0.50 * sin(2.0 * .pi * phase) + 0.28 * sin(4.0 * .pi * phase) + 0.14 * sin(6.0 * .pi * phase) + 0.08 * sin(8.0 * .pi * phase)
        }
    }
}
