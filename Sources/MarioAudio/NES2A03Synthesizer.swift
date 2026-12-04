import Foundation
import AVFoundation
import AudioToolbox
import os
import MarioCore

// MARK: - Public Headless Diagnostic Report

public struct AudioDiagnosticReport: Sendable, Codable {
    public let name: String
    public let category: String
    public let durationSeconds: Double
    public let rmsAmplitude: Double
    public let peakAmplitude: Double
    public let zeroCrossings: Int
    public let clippedSamples: Int
    public let passed: Bool

    public init(
        name: String,
        category: String,
        durationSeconds: Double,
        rmsAmplitude: Double,
        peakAmplitude: Double,
        zeroCrossings: Int,
        clippedSamples: Int,
        passed: Bool
    ) {
        self.name = name
        self.category = category
        self.durationSeconds = durationSeconds
        self.rmsAmplitude = rmsAmplitude
        self.peakAmplitude = peakAmplitude
        self.zeroCrossings = zeroCrossings
        self.clippedSamples = clippedSamples
        self.passed = passed
    }
}

// MARK: - Ricoh 2A03 APU Channel State Machines (Zero-Allocation Value Types)

private struct APUPulseChannel: Sendable {
    let isChannel1: Bool
    var enabled: Bool = true

    // $4000 / $4004: DDLC VVVV
    var dutyMode: Int = 2
    var lengthHaltOrEnvLoop: Bool = false
    var constantVolume: Bool = true
    var volumeOrEnvPeriod: Int = 0

    // Hardware envelope
    var envStartFlag: Bool = false
    var envDivider: Int = 0
    var envDecayLevel: Int = 0

    // $4001 / $4005: EPPP NSSS hardware frequency sweep
    var sweepEnabled: Bool = false
    var sweepPeriod: Int = 0
    var sweepNegate: Bool = false
    var sweepShift: Int = 0
    var sweepReloadFlag: Bool = false
    var sweepDivider: Int = 0

    // 11-bit timer & 5-bit length counter
    var timerPeriod: Int = 0
    var lengthCounter: Int = 0
    var phase: Double = 0.0

    init(isChannel1: Bool) {
        self.isChannel1 = isChannel1
    }

    @inline(__always)
    mutating func writeControl(_ value: UInt8) {
        dutyMode = Int((value >> 6) & 0x03)
        lengthHaltOrEnvLoop = (value & 0x20) != 0
        constantVolume = (value & 0x10) != 0
        volumeOrEnvPeriod = Int(value & 0x0F)
    }

    @inline(__always)
    mutating func writeSweep(_ value: UInt8) {
        sweepEnabled = (value & 0x80) != 0
        sweepPeriod = Int((value >> 4) & 0x07)
        sweepNegate = (value & 0x08) != 0
        sweepShift = Int(value & 0x07)
        sweepReloadFlag = true
    }

    @inline(__always)
    mutating func writeTimerLow(_ value: UInt8) {
        timerPeriod = (timerPeriod & 0x0700) | Int(value)
    }

    @inline(__always)
    mutating func writeTimerHigh(_ value: UInt8) {
        timerPeriod = (timerPeriod & 0x00FF) | (Int(value & 0x07) << 8)
        if enabled {
            let idx = Int((value >> 3) & 0x1F)
            lengthCounter = MarioMusicScores.lengthCounterTable[idx]
        }
        envDecayLevel = 15
        envDivider = volumeOrEnvPeriod
        envStartFlag = true
    }

    @inline(__always)
    func sweepTargetPeriod() -> Int {
        let delta = timerPeriod >> sweepShift
        if sweepNegate {
            return timerPeriod - delta - (isChannel1 ? 1 : 0)
        } else {
            return timerPeriod + delta
        }
    }

    @inline(__always)
    func isSweepMuted() -> Bool {
        return timerPeriod < 8 || sweepTargetPeriod() > 0x07FF
    }

    @inline(__always)
    mutating func clockEnvelope() {
        if envStartFlag {
            envStartFlag = false
            envDecayLevel = 15
            envDivider = volumeOrEnvPeriod
        } else if envDivider > 0 {
            envDivider -= 1
        } else {
            envDivider = volumeOrEnvPeriod
            if envDecayLevel > 0 {
                envDecayLevel -= 1
            } else if lengthHaltOrEnvLoop {
                envDecayLevel = 15
            }
        }
    }

    @inline(__always)
    mutating func clockLengthAndSweep() {
        if !lengthHaltOrEnvLoop && lengthCounter > 0 {
            lengthCounter -= 1
        }
        let target = sweepTargetPeriod()
        if sweepDivider == 0 && sweepEnabled && sweepShift > 0 && !isSweepMuted() {
            timerPeriod = max(0, target)
        }
        if sweepDivider == 0 || sweepReloadFlag {
            sweepDivider = sweepPeriod
            sweepReloadFlag = false
        } else {
            sweepDivider -= 1
        }
    }

    @inline(__always)
    func currentEnvelopeVolume() -> Int {
        if !enabled || lengthCounter == 0 || isSweepMuted() {
            return 0
        }
        return constantVolume ? volumeOrEnvPeriod : envDecayLevel
    }

    @inline(__always)
    private static func polyBLEP(t: Double, dt: Double) -> Double {
        if t < dt {
            let x = t / dt
            return x + x - x * x - 1.0
        } else if t > 1.0 - dt {
            let x = (t - 1.0) / dt
            return x * x + x + x + 1.0
        }
        return 0.0
    }

    @inline(__always)
    mutating func sampleOutput(cyclesPerSample: Double) -> Double {
        let vol = currentEnvelopeVolume()
        guard timerPeriod >= 8 else { return 0.0 }
        let dt = cyclesPerSample / (16.0 * Double(timerPeriod + 1))
        let currentPhase = phase
        var nextPhase = currentPhase + dt
        if nextPhase >= 1.0 {
            nextPhase -= floor(nextPhase)
        }
        phase = nextPhase

        guard vol > 0 else { return 0.0 }

        let dutyWidth: Double
        switch dutyMode {
        case 0: dutyWidth = 0.125
        case 1: dutyWidth = 0.25
        case 2: dutyWidth = 0.50
        default: dutyWidth = 0.75
        }

        var wave: Double = (currentPhase < dutyWidth) ? 1.0 : 0.0
        if dt > 0.0 && dt < 0.5 {
            wave += 0.5 * Self.polyBLEP(t: currentPhase, dt: dt)
            var fallingPhase = currentPhase - dutyWidth
            if fallingPhase < 0.0 { fallingPhase += 1.0 }
            wave -= 0.5 * Self.polyBLEP(t: fallingPhase, dt: dt)
            if wave < 0.0 { wave = 0.0 }
            if wave > 1.0 { wave = 1.0 }
        }
        return Double(vol) * wave
    }
}

private struct APUTriangleChannel: Sendable {
    var enabled: Bool = true
    var controlFlag: Bool = false
    var linearReloadValue: Int = 0
    var linearCounter: Int = 0
    var linearReloadFlag: Bool = false
    var timerPeriod: Int = 0
    var lengthCounter: Int = 0
    var phase: Double = 0.0
    var currentStep: Int = 0

    @inline(__always)
    mutating func writeControl(_ value: UInt8) {
        controlFlag = (value & 0x80) != 0
        linearReloadValue = Int(value & 0x7F)
        if linearReloadFlag {
            linearCounter = linearReloadValue
        }
    }

    @inline(__always)
    mutating func silenceForRest() {
        controlFlag = false
        linearReloadValue = 0
        linearCounter = 0
        linearReloadFlag = false
    }

    @inline(__always)
    mutating func writeTimerLow(_ value: UInt8) {
        timerPeriod = (timerPeriod & 0x0700) | Int(value)
    }

    @inline(__always)
    mutating func writeTimerHigh(_ value: UInt8) {
        timerPeriod = (timerPeriod & 0x00FF) | (Int(value & 0x07) << 8)
        if enabled {
            let idx = Int((value >> 3) & 0x1F)
            lengthCounter = MarioMusicScores.lengthCounterTable[idx]
        }
        linearReloadFlag = true
    }

    @inline(__always)
    mutating func clockLinearCounter() {
        if linearReloadFlag {
            linearCounter = linearReloadValue
        } else if linearCounter > 0 {
            linearCounter -= 1
        }
        if !controlFlag {
            linearReloadFlag = false
        }
    }

    @inline(__always)
    mutating func clockLengthCounter() {
        if !controlFlag && lengthCounter > 0 {
            lengthCounter -= 1
        }
    }

    @inline(__always)
    private static func stepValue(_ step: Int) -> Double {
        let s = step & 31
        return Double(s < 16 ? (15 - s) : (s - 16))
    }

    @inline(__always)
    mutating func sampleOutput(cyclesPerSample: Double) -> Double {
        if enabled && lengthCounter > 0 && linearCounter > 0 && timerPeriod >= 2 {
            // 4x oversampled 32-step quantized triangle sequencer for crisp alias-free NES bass
            let subInc = (cyclesPerSample * 0.25) / (32.0 * Double(timerPeriod + 1))
            var accum = 0.0
            for _ in 0..<4 {
                phase += subInc
                if phase >= 1.0 {
                    phase -= floor(phase)
                }
                let s = Int(phase * 32.0) & 31
                currentStep = s
                accum += Self.stepValue(s)
            }
            return accum * 0.25
        }
        // Hold current 4-bit DAC step when gated to avoid zero-snap pop clicks (authentic 2A03 behavior)
        return Self.stepValue(currentStep)
    }
}

private struct APUNoiseChannel: Sendable {
    var enabled: Bool = true
    var lengthHaltOrEnvLoop: Bool = false
    var constantVolume: Bool = true
    var volumeOrEnvPeriod: Int = 0

    var envStartFlag: Bool = false
    var envDivider: Int = 0
    var envDecayLevel: Int = 0

    var shortMetallicMode: Bool = false
    var periodCycles: Double = 4.0
    var lengthCounter: Int = 0
    var shiftRegister: UInt16 = 1
    var cycleAccumulator: Double = 0.0

    @inline(__always)
    mutating func writeControl(_ value: UInt8) {
        lengthHaltOrEnvLoop = (value & 0x20) != 0
        constantVolume = (value & 0x10) != 0
        volumeOrEnvPeriod = Int(value & 0x0F)
    }

    @inline(__always)
    mutating func writePeriod(_ value: UInt8) {
        shortMetallicMode = (value & 0x80) != 0
        let idx = Int(value & 0x0F)
        periodCycles = MarioMusicScores.noisePeriodCycles[idx]
    }

    @inline(__always)
    mutating func writeLength(_ value: UInt8) {
        if enabled {
            let idx = Int((value >> 3) & 0x1F)
            lengthCounter = MarioMusicScores.lengthCounterTable[idx]
        }
        envDecayLevel = 15
        envDivider = volumeOrEnvPeriod
        envStartFlag = true
    }

    @inline(__always)
    mutating func clockEnvelope() {
        if envStartFlag {
            envStartFlag = false
            envDecayLevel = 15
            envDivider = volumeOrEnvPeriod
        } else if envDivider > 0 {
            envDivider -= 1
        } else {
            envDivider = volumeOrEnvPeriod
            if envDecayLevel > 0 {
                envDecayLevel -= 1
            } else if lengthHaltOrEnvLoop {
                envDecayLevel = 15
            }
        }
    }

    @inline(__always)
    mutating func clockLengthCounter() {
        if !lengthHaltOrEnvLoop && lengthCounter > 0 {
            lengthCounter -= 1
        }
    }

    @inline(__always)
    mutating func sampleOutput(cyclesPerSample: Double) -> Double {
        cycleAccumulator += cyclesPerSample
        let p = max(4.0, periodCycles)
        var guardIterations = 0
        while cycleAccumulator >= p && guardIterations < 64 {
            cycleAccumulator -= p
            let tapShift: UInt16 = shortMetallicMode ? 6 : 1
            let feedback = (shiftRegister & 1) ^ ((shiftRegister >> tapShift) & 1)
            shiftRegister = (shiftRegister >> 1) | (feedback << 14)
            guardIterations += 1
        }
        if cycleAccumulator >= p {
            cycleAccumulator = cycleAccumulator.truncatingRemainder(dividingBy: p)
        }
        if !enabled || lengthCounter == 0 || (shiftRegister & 1) != 0 {
            return 0.0
        }
        let vol = constantVolume ? volumeOrEnvPeriod : envDecayLevel
        return Double(vol)
    }
}

// MARK: - Complete 1985 Koji Kondo Sound Engine + 2A03 Mixer Core

private struct NES2A03Core: Sendable {
    static let ntscCPUClock: Double = 1_789_772.7272727
    static let cyclesPerNMIFrame: Double = 29_780.5 // 60.0988 Hz
    static let cyclesPerAPUStep: Double = 7_456.4   // 5-step APU Frame Counter (37,282 CPU cycles / 5 -> 192 Hz Qtr / 96 Hz Half)

    let sampleRate: Double
    let cyclesPerSample: Double
    let hpfCoeff: Double
    let lpfAlpha: Double

    var volume: Float = 0.85
    var isMuted: Bool = false

    var pulse1 = APUPulseChannel(isChannel1: true)
    var pulse2 = APUPulseChannel(isChannel1: false)
    var triangle = APUTriangleChannel()
    var noise = APUNoiseChannel()
    var dacCounter: Int = 0

    // High-level requested track state (idempotent across per-frame calls)
    var requestedTrack: AudioTrack = .none
    var requestedHurryUp: Bool = false
    var hurryUpActive: Bool = false

    // SoundEngine queues & active buffers
    var square1Queue: UInt8 = 0
    var square2Queue: UInt8 = 0
    var noiseQueue: UInt8 = 0
    var pauseSfxTimer: Int = 0
    var skidSfxTimer: Int = 0

    var square1Buffer: UInt8 = 0
    var square2Buffer: UInt8 = 0
    var noiseBuffer: UInt8 = 0
    var sq1SfxLenCounter: Int = 0
    var sq2SfxLenCounter: Int = 0
    var sfxSecondaryCounter: Int = 0
    var noiseSfxLenCounter: Int = 0

    var areaMusicQueue: UInt8 = 0
    var eventMusicQueue: UInt8 = 0
    var areaMusicBuffer: UInt8 = 0
    var areaMusicBufferAlt: UInt8 = 0
    var savedAreaMusicBeforeSilence: UInt8 = 0
    var eventMusicBuffer: UInt8 = 0

    var groundMusicHeaderOfs: Int = 0x10
    var noteLenLookupTblOfs: Int = 0
    var noteLengthTblAdder: Int = 0

    var musicDataBase: Int = 0
    var offsetSquare2: Int = 0
    var offsetSquare1: Int = 0
    var offsetTriangle: Int = 0
    var offsetNoise: Int = 0
    var noiseLoopbackOfs: Int = 0
    var triangleHalted: Bool = false

    var sq2NoteLenCounter: UInt8 = 1
    var sq2NoteLenBuffer: UInt8 = 1
    var sq1NoteLenCounter: UInt8 = 1
    var triNoteLenCounter: UInt8 = 1
    var triNoteLenBuffer: UInt8 = 1
    var noiseBeatLenCounter: UInt8 = 1

    var sq2EnvelopeCtrl: Int = 0
    var sq1EnvelopeCtrl: Int = 0
    var altRegContentFlag: UInt8 = 0

    // Timing & Analog Output Filter State
    var nmiCycleAccum: Double = 29_780.5 // Fire first frame update immediately on sample 0
    var apuStepCycleAccum: Double = 0.0
    var apuStepIndex: Int = 0
    var hpfPrevInput: Double = 0.0
    var hpfPrevOutput: Double = 0.0
    var lpfState: Double = 0.0

    init(sampleRate: Double) {
        let clampedSR = max(8_000.0, sampleRate)
        self.sampleRate = clampedSR
        self.cyclesPerSample = Self.ntscCPUClock / clampedSR
        self.hpfCoeff = exp(-2.0 * Double.pi * 37.0 / clampedSR)
        self.lpfAlpha = 1.0 - exp(-2.0 * Double.pi * 14_000.0 / clampedSR)
    }

    // MARK: - High-Level Track & SFX Control

    mutating func setTrack(_ track: AudioTrack, hurryUp: Bool) {
        if track == requestedTrack && hurryUp == requestedHurryUp {
            return
        }

        let previousTrack = requestedTrack
        let previousHurry = requestedHurryUp
        requestedTrack = track
        requestedHurryUp = hurryUp

        if track == .none {
            if areaMusicBuffer != 0 {
                savedAreaMusicBeforeSilence = areaMusicBuffer
            } else if areaMusicBufferAlt != 0 {
                savedAreaMusicBeforeSilence = areaMusicBufferAlt
            }
            hurryUpActive = false
            noteLengthTblAdder = 0
            areaMusicQueue = 0
            eventMusicQueue = 0
            areaMusicBuffer = 0
            areaMusicBufferAlt = 0
            eventMusicBuffer = 0
            triangle.silenceForRest()
            if square1Buffer == 0 { pulse1.writeControl(0x90) }
            if square2Buffer == 0 { pulse2.writeControl(0x90) }
            return
        }

        let routing = MarioMusicScores.routing(for: track)

        // If the 3-phrase TimeRunningOut warning fanfare is actively playing (e.g. triggered via .warningHurry),
        // preserve it through completion and update the target area music so it resumes seamlessly at hurry-up speed.
        if !routing.isEventMusic && hurryUp &&
            (eventMusicBuffer == MarioMusicScores.eventTimeRunningOutMusic ||
             eventMusicQueue == MarioMusicScores.eventTimeRunningOutMusic) {
            hurryUpActive = true
            noteLengthTblAdder = 0x08
            areaMusicBufferAlt = routing.mask
            return
        }

        // Same looping area track transitioning from normal -> hurryUp:
        // play the urgent TimeRunningOut fanfare first, then resume at hurry-up speed!
        if track == previousTrack && !previousHurry && hurryUp && !routing.isEventMusic {
            hurryUpActive = true
            noteLengthTblAdder = 0x08
            if eventMusicBuffer != MarioMusicScores.eventTimeRunningOutMusic {
                eventMusicQueue = MarioMusicScores.eventTimeRunningOutMusic
            }
            return
        }

        hurryUpActive = hurryUp
        noteLengthTblAdder = hurryUp ? 0x08 : 0x00

        if routing.isEventMusic {
            areaMusicQueue = 0
            areaMusicBuffer = 0
            areaMusicBufferAlt = 0
            eventMusicQueue = routing.mask
        } else {
            eventMusicQueue = 0
            areaMusicQueue = routing.mask
        }
    }

    mutating func triggerSFX(_ sfx: SoundEffect) {
        switch sfx {
        case .jumpSmall:
            square1Queue |= MarioMusicScores.sfx1SmallJump
        case .jumpSuper:
            square1Queue |= MarioMusicScores.sfx1BigJump
        case .stomp:
            square1Queue |= MarioMusicScores.sfx1EnemyStomp
        case .kick:
            square1Queue |= MarioMusicScores.sfx1EnemySmack
        case .bump:
            square1Queue |= MarioMusicScores.sfx1Bump
        case .breakBlock:
            noiseQueue |= MarioMusicScores.sfxNoiseBrickShatter
        case .coin:
            square2Queue |= MarioMusicScores.sfx2CoinGrab
        case .powerUpAppear:
            square2Queue |= MarioMusicScores.sfx2GrowPowerUp
        case .powerUpCollect:
            square2Queue |= MarioMusicScores.sfx2PowerUpGrab
        case .oneUp:
            square2Queue |= MarioMusicScores.sfx2ExtraLife
        case .pipeAndShrink:
            square1Queue |= MarioMusicScores.sfx1PipeDownInjury
        case .fireball:
            square1Queue |= MarioMusicScores.sfx1Fireball
        case .flagpole:
            square1Queue |= MarioMusicScores.sfx1Flagpole
        case .firework:
            square2Queue |= MarioMusicScores.sfx2Blast
        case .bowserFall:
            square2Queue |= MarioMusicScores.sfx2BowserFall
        case .bowserFire:
            noiseQueue |= MarioMusicScores.sfxNoiseBowserFlame
        case .pause:
            pauseSfxTimer = 0x2A
        case .warningHurry:
            hurryUpActive = true
            noteLengthTblAdder = 0x08
            if areaMusicBuffer == 0 && areaMusicBufferAlt == 0 && savedAreaMusicBeforeSilence != 0 {
                areaMusicBufferAlt = savedAreaMusicBeforeSilence
            }
            if eventMusicBuffer != MarioMusicScores.eventTimeRunningOutMusic {
                eventMusicQueue = MarioMusicScores.eventTimeRunningOutMusic
            }
        case .timerTick:
            square2Queue |= MarioMusicScores.sfx2TimerTick
        case .skid:
            skidSfxTimer = 0x0A
        case .vine:
            square2Queue |= MarioMusicScores.sfx2GrowVine
        }
    }

    // MARK: - PRG-ROM Safe Byte Access

    @inline(__always)
    private func romByte(_ index: Int) -> UInt8 {
        let rom = MarioMusicScores.prgAudioROM
        guard index >= 0 && index < rom.count else { return 0 }
        return rom[index]
    }

    @inline(__always)
    private mutating func writeMasterControl(_ mask: UInt8) {
        pulse1.enabled = (mask & 0x01) != 0
        if !pulse1.enabled { pulse1.lengthCounter = 0 }

        pulse2.enabled = (mask & 0x02) != 0
        if !pulse2.enabled { pulse2.lengthCounter = 0 }

        triangle.enabled = (mask & 0x04) != 0
        if !triangle.enabled { triangle.lengthCounter = 0 }

        noise.enabled = (mask & 0x08) != 0
        if !noise.enabled { noise.lengthCounter = 0 }
    }

    @discardableResult
    @inline(__always)
    private mutating func dumpFreqRegs(channel: Int, noteOffset: UInt8) -> Bool {
        let base = MarioMusicScores.freqRegLookupOffset + Int(noteOffset)
        let lo = romByte(base + 1)
        if lo == 0 {
            return true // Rest note (Z = 1)
        }
        let hi = romByte(base) | 0x08
        switch channel {
        case 1:
            pulse1.writeTimerLow(lo)
            pulse1.writeTimerHigh(hi)
        case 2:
            pulse2.writeTimerLow(lo)
            pulse2.writeTimerHigh(hi)
        default:
            triangle.writeTimerLow(lo)
            triangle.writeTimerHigh(hi)
        }
        return false
    }

    @inline(__always)
    private mutating func playSq1Sfx(note: UInt8, ctrl: UInt8, sweep: UInt8) {
        pulse1.writeSweep(sweep)
        pulse1.writeControl(ctrl)
        dumpFreqRegs(channel: 1, noteOffset: note)
    }

    @inline(__always)
    private mutating func playSq2Sfx(note: UInt8, ctrl: UInt8, sweep: UInt8) {
        pulse2.writeControl(ctrl)
        pulse2.writeSweep(sweep)
        dumpFreqRegs(channel: 2, noteOffset: note)
    }

    @inline(__always)
    private mutating func stopSquare1Sfx() {
        square1Buffer = 0
        writeMasterControl(0x0E)
        writeMasterControl(0x0F)
    }

    @inline(__always)
    private mutating func stopSquare2Sfx(clearBuffer: Bool) {
        if clearBuffer {
            square2Buffer = 0
        }
        writeMasterControl(0x0D)
        writeMasterControl(0x0F)
    }

    // MARK: - 60.0988 Hz SoundEngine Frame Step

    mutating func stepSoundEngineFrame() {
        // 1. Non-blocking 4-tone Pause chime (E6-C6-E6-C6) & Tire-Scuff Skid SFX
        if pauseSfxTimer > 0 {
            let c = pauseSfxTimer
            if c == 0x2A || c == 0x1E {
                square1Buffer = 0xFF
                playSq1Sfx(note: 0x44, ctrl: 0x84, sweep: 0x7F)
            } else if c == 0x24 || c == 0x18 {
                playSq1Sfx(note: 0x64, ctrl: 0x84, sweep: 0x7F)
            }
            pauseSfxTimer -= 1
            if pauseSfxTimer == 0 {
                stopSquare1Sfx()
            }
            square1Queue = 0
            square2Queue = 0
            noiseQueue = 0
            return
        }

        if skidSfxTimer > 0 {
            let c = skidSfxTimer
            square1Buffer = 0xFE
            let note: UInt8 = (c & 1) == 0 ? 0x54 : 0x4E
            playSq1Sfx(note: note, ctrl: UInt8(0x58 + (c / 2)), sweep: 0x9B)
            noise.writeControl(UInt8(0x14 + (c / 3)))
            noise.writePeriod((c & 1) == 0 ? 0x83 : 0x84)
            noise.writeLength(0x18)
            skidSfxTimer -= 1
            if skidSfxTimer == 0 {
                stopSquare1Sfx()
                noise.writeControl(0xF0)
            }
        }

        // 2. Standard 1985 SoundEngine Handlers
        if skidSfxTimer == 0 {
            handleSquare1Sfx()
        }
        handleSquare2Sfx()
        if skidSfxTimer == 0 {
            handleNoiseSfx()
        }
        handleMusic()

        areaMusicQueue = 0
        eventMusicQueue = 0
        square1Queue = 0
        square2Queue = 0
        noiseQueue = 0

        // Authentic SMB1 $4011 DAC_Counter ramp (used on Overworld & Underwater for warm TND balance)
        if (areaMusicBuffer & 0x03) != 0 {
            if dacCounter < 0x30 {
                dacCounter += 1
            }
        } else if dacCounter > 0 {
            dacCounter -= 1
        }
    }

    // MARK: - Square 1 SFX Handler

    private mutating func handleSquare1Sfx() {
        let q = square1Queue
        if q != 0 {
            square1Buffer = q
            if (q & MarioMusicScores.sfx1SmallJump) != 0 {
                playSq1Sfx(note: 0x26, ctrl: 0x82, sweep: 0xA7)
                sq1SfxLenCounter = 0x28
                continueJumpSfx()
                return
            } else if (q & MarioMusicScores.sfx1BigJump) != 0 {
                playSq1Sfx(note: 0x18, ctrl: 0x82, sweep: 0xA7)
                sq1SfxLenCounter = 0x28
                continueJumpSfx()
                return
            } else if (q & MarioMusicScores.sfx1Bump) != 0 {
                sq1SfxLenCounter = 0x0A
                playSq1Sfx(note: 0x0C, ctrl: 0x9E, sweep: 0x93)
                continueBumpOrThrowSfx()
                return
            } else if (q & MarioMusicScores.sfx1EnemyStomp) != 0 {
                sq1SfxLenCounter = 0x0E
                playSq1Sfx(note: 0x26, ctrl: 0x9E, sweep: 0x9C)
                continueSwimStompSfx()
                return
            } else if (q & MarioMusicScores.sfx1EnemySmack) != 0 {
                sq1SfxLenCounter = 0x0E
                playSq1Sfx(note: 0x28, ctrl: 0x9F, sweep: 0xCB)
                decrementSfx1Length()
                return
            } else if (q & MarioMusicScores.sfx1PipeDownInjury) != 0 {
                sq1SfxLenCounter = 0x2F
                continuePipeDownSfx()
                return
            } else if (q & MarioMusicScores.sfx1Fireball) != 0 {
                sq1SfxLenCounter = 0x05
                playSq1Sfx(note: 0x0C, ctrl: 0x9E, sweep: 0x99)
                continueBumpOrThrowSfx()
                return
            } else if (q & MarioMusicScores.sfx1Flagpole) != 0 {
                sq1SfxLenCounter = 0x40
                dumpFreqRegs(channel: 1, noteOffset: 0x62)
                pulse1.writeControl(0x99)
                pulse1.writeSweep(0xBC)
                decrementSfx1Length()
                return
            }
        }

        let b = square1Buffer
        guard b != 0 else { return }
        if (b & (MarioMusicScores.sfx1SmallJump | MarioMusicScores.sfx1BigJump)) != 0 {
            continueJumpSfx()
        } else if (b & (MarioMusicScores.sfx1Bump | MarioMusicScores.sfx1Fireball)) != 0 {
            continueBumpOrThrowSfx()
        } else if (b & MarioMusicScores.sfx1EnemyStomp) != 0 {
            continueSwimStompSfx()
        } else if (b & MarioMusicScores.sfx1EnemySmack) != 0 {
            continueSmackEnemySfx()
        } else if (b & MarioMusicScores.sfx1PipeDownInjury) != 0 {
            continuePipeDownSfx()
        } else if (b & MarioMusicScores.sfx1Flagpole) != 0 {
            decrementSfx1Length()
        }
    }

    private mutating func continueJumpSfx() {
        if sq1SfxLenCounter == 0x25 {
            pulse1.writeControl(0x5F)
            pulse1.writeSweep(0xF6)
        } else if sq1SfxLenCounter == 0x20 {
            pulse1.writeControl(0x48)
            pulse1.writeSweep(0xBC)
        }
        decrementSfx1Length()
    }

    private mutating func continueBumpOrThrowSfx() {
        if sq1SfxLenCounter == 0x06 {
            pulse1.writeSweep(0xBB)
        }
        decrementSfx1Length()
    }

    private mutating func continueSwimStompSfx() {
        let idx = sq1SfxLenCounter - 1
        let table = MarioMusicScores.swimStompEnvelopeData
        if idx >= 0 && idx < table.count {
            pulse1.writeControl(table[idx])
        }
        if sq1SfxLenCounter == 0x06 {
            pulse1.writeTimerLow(0x9E)
        }
        decrementSfx1Length()
    }

    private mutating func continueSmackEnemySfx() {
        if sq1SfxLenCounter == 0x08 {
            pulse1.writeTimerLow(0xA0)
            pulse1.writeControl(0x9F)
        } else {
            pulse1.writeControl(0x90)
        }
        decrementSfx1Length()
    }

    private mutating func continuePipeDownSfx() {
        let c = sq1SfxLenCounter
        if (c & 0x03) == 0 && (c & 0x08) != 0 {
            playSq1Sfx(note: 0x44, ctrl: 0x9A, sweep: 0x91)
        }
        decrementSfx1Length()
    }

    private mutating func decrementSfx1Length() {
        sq1SfxLenCounter -= 1
        if sq1SfxLenCounter <= 0 {
            stopSquare1Sfx()
        }
    }

    // MARK: - Square 2 SFX Handler

    private mutating func handleSquare2Sfx() {
        // Uninterruptible 1-UP fanfare priority (exact 1985 Square2SfxHandler behavior)
        if (square2Buffer & MarioMusicScores.sfx2ExtraLife) != 0 {
            continueExtraLifeSfx()
            return
        }

        let q = square2Queue
        if q != 0 {
            square2Buffer = q
            if (q & MarioMusicScores.sfx2BowserFall) != 0 {
                sq2SfxLenCounter = 0x38
                playSq2Sfx(note: 0x18, ctrl: 0x9F, sweep: 0xC4)
                decrementSfx2Length()
                return
            } else if (q & MarioMusicScores.sfx2CoinGrab) != 0 {
                sq2SfxLenCounter = 0x35
                playSq2Sfx(note: 0x42, ctrl: 0x8D, sweep: 0x7F)
                continueCoinOrTimerTickSfx()
                return
            } else if (q & MarioMusicScores.sfx2GrowPowerUp) != 0 {
                sq2SfxLenCounter = 0x10
                pulse2.writeSweep(0x7F)
                sfxSecondaryCounter = 0
                continueGrowItemsSfx()
                return
            } else if (q & MarioMusicScores.sfx2GrowVine) != 0 {
                sq2SfxLenCounter = 0x20
                pulse2.writeSweep(0x7F)
                sfxSecondaryCounter = 0
                continueGrowItemsSfx()
                return
            } else if (q & MarioMusicScores.sfx2Blast) != 0 {
                sq2SfxLenCounter = 0x20
                playSq2Sfx(note: 0x5E, ctrl: 0x9F, sweep: 0x94)
                decrementSfx2Length()
                return
            } else if (q & MarioMusicScores.sfx2TimerTick) != 0 {
                sq2SfxLenCounter = 0x06
                playSq2Sfx(note: 0x42, ctrl: 0x98, sweep: 0x7F)
                continueCoinOrTimerTickSfx()
                return
            } else if (q & MarioMusicScores.sfx2PowerUpGrab) != 0 {
                sq2SfxLenCounter = 0x36
                continuePowerUpGrabSfx()
                return
            } else if (q & MarioMusicScores.sfx2ExtraLife) != 0 {
                sq2SfxLenCounter = 0x30
                continueExtraLifeSfx()
                return
            }
        }

        let b = square2Buffer
        guard b != 0 else { return }
        if (b & MarioMusicScores.sfx2BowserFall) != 0 {
            if sq2SfxLenCounter == 0x08 {
                playSq2Sfx(note: 0x5A, ctrl: 0x9F, sweep: 0xA4)
            }
            decrementSfx2Length()
        } else if (b & (MarioMusicScores.sfx2CoinGrab | MarioMusicScores.sfx2TimerTick)) != 0 {
            continueCoinOrTimerTickSfx()
        } else if (b & (MarioMusicScores.sfx2GrowPowerUp | MarioMusicScores.sfx2GrowVine)) != 0 {
            continueGrowItemsSfx()
        } else if (b & MarioMusicScores.sfx2Blast) != 0 {
            if sq2SfxLenCounter == 0x18 {
                playSq2Sfx(note: 0x18, ctrl: 0x9F, sweep: 0x93)
            }
            decrementSfx2Length()
        } else if (b & MarioMusicScores.sfx2PowerUpGrab) != 0 {
            continuePowerUpGrabSfx()
        } else if (b & MarioMusicScores.sfx2ExtraLife) != 0 {
            continueExtraLifeSfx()
        }
    }

    private mutating func continueCoinOrTimerTickSfx() {
        if sq2SfxLenCounter == 0x30 {
            pulse2.writeTimerLow(0x54) // B5 -> E6 iconic coin step
        }
        decrementSfx2Length()
    }

    private mutating func continuePowerUpGrabSfx() {
        let c = sq2SfxLenCounter
        if (c & 1) == 0 {
            let idx = (c >> 1) - 1
            let table = MarioMusicScores.powerUpGrabFreqData
            if idx >= 0 && idx < table.count {
                playSq2Sfx(note: table[idx], ctrl: 0x5D, sweep: 0x7F)
            }
        }
        decrementSfx2Length()
    }

    private mutating func continueExtraLifeSfx() {
        let c = sq2SfxLenCounter
        if (c & 0x07) == 0 {
            let idx = (c >> 3) - 1
            let table = MarioMusicScores.extraLifeFreqData
            if idx >= 0 && idx < table.count {
                playSq2Sfx(note: table[idx], ctrl: 0x82, sweep: 0x7F)
            }
        }
        decrementSfx2Length()
    }

    private mutating func continueGrowItemsSfx() {
        sfxSecondaryCounter += 1
        let y = sfxSecondaryCounter >> 1
        if y == sq2SfxLenCounter {
            stopSquare2Sfx(clearBuffer: true)
            return
        }
        pulse2.writeControl(0x9D)
        let table = MarioMusicScores.powerUpVineGrowFreqData
        if y >= 0 && y < table.count {
            dumpFreqRegs(channel: 2, noteOffset: table[y])
        }
    }

    private mutating func decrementSfx2Length() {
        sq2SfxLenCounter -= 1
        if sq2SfxLenCounter <= 0 {
            stopSquare2Sfx(clearBuffer: true)
        }
    }

    // MARK: - Noise SFX Handler

    private mutating func handleNoiseSfx() {
        let q = noiseQueue
        if q != 0 {
            noiseBuffer = q
            if (q & MarioMusicScores.sfxNoiseBrickShatter) != 0 {
                noiseSfxLenCounter = 0x20
                continueBrickShatterSfx()
                return
            } else if (q & MarioMusicScores.sfxNoiseBowserFlame) != 0 {
                noiseSfxLenCounter = 0x40
                continueBowserFlameSfx()
                return
            }
        }

        let b = noiseBuffer
        guard b != 0 else { return }
        if (b & MarioMusicScores.sfxNoiseBrickShatter) != 0 {
            continueBrickShatterSfx()
        } else if (b & MarioMusicScores.sfxNoiseBowserFlame) != 0 {
            continueBowserFlameSfx()
        }
    }

    private mutating func continueBrickShatterSfx() {
        let c = noiseSfxLenCounter
        if (c & 1) == 1 {
            let y = c >> 1
            let freqTable = MarioMusicScores.brickShatterFreqData
            if y >= 0 && y < 16 && y < freqTable.count {
                noise.writeControl(romByte(MarioMusicScores.brickShatterEnvOffset + y))
                noise.writePeriod(freqTable[y])
                noise.writeLength(0x18)
            }
        }
        decrementNoiseSfxLength()
    }

    private mutating func continueBowserFlameSfx() {
        let y = (noiseSfxLenCounter >> 1) - 1
        if y >= 0 && y < 32 {
            noise.writeControl(romByte(MarioMusicScores.bowserFlameEnvOffset + y))
            noise.writePeriod(0x0F)
            noise.writeLength(0x18)
        }
        decrementNoiseSfxLength()
    }

    private mutating func decrementNoiseSfxLength() {
        noiseSfxLenCounter -= 1
        if noiseSfxLenCounter <= 0 {
            noise.writeControl(0xF0)
            noiseBuffer = 0
        }
    }

    // MARK: - 4-Channel Koji Kondo Music Sequencer

    @inline(__always)
    private func processLengthData(_ rawByte: UInt8) -> UInt8 {
        let idx = Int(rawByte & 0x07) + noteLenLookupTblOfs + noteLengthTblAdder
        return max(1, romByte(MarioMusicScores.musicLengthLookupOffset + idx))
    }

    @inline(__always)
    private func alternateLengthLookup(_ rawByte: UInt8) -> UInt8 {
        let idx3 = ((rawByte & 0x01) << 2) | ((rawByte >> 6) & 0x03)
        return processLengthData(idx3)
    }

    @inline(__always)
    private func loadMusicControlRegs() -> (envStart: Int, ctrl: UInt8, sweep: UInt8) {
        if (eventMusicBuffer & MarioMusicScores.eventEndOfCastleMusic) != 0 {
            return (0x04, 0x82, 0x7F)
        } else if (areaMusicBuffer & 0x7D) == 0 {
            return (0x28, 0x82, 0x7F)
        } else {
            return (0x08, 0x82, 0x7F)
        }
    }

    @inline(__always)
    private func loadMusicEnvelopeByte(_ offset: Int) -> UInt8 {
        let clamped = max(0, offset)
        if (eventMusicBuffer & MarioMusicScores.eventEndOfCastleMusic) != 0 {
            return romByte(MarioMusicScores.endOfCastleEnvOffset + min(clamped, 3))
        } else if (areaMusicBuffer & 0x7D) == 0 {
            return romByte(MarioMusicScores.waterEventEnvOffset + min(clamped, 39))
        } else {
            return romByte(MarioMusicScores.areaMusicEnvOffset + min(clamped, 7))
        }
    }

    @inline(__always)
    private static func firstSetBitIndex(_ mask: UInt8, baseY: Int) -> Int {
        var y = baseY
        var v = mask
        for _ in 0..<8 {
            y += 1
            if (v & 1) != 0 {
                return y
            }
            v >>= 1
        }
        return baseY + 1
    }

    private mutating func loadHeader(atY y: Int) {
        let hdrOfs = Int(romByte(y - 1))
        noteLenLookupTblOfs = Int(romByte(hdrOfs))
        let addrLo = Int(romByte(hdrOfs + 1))
        let addrHi = Int(romByte(hdrOfs + 2))
        let fullAddr = addrLo | (addrHi << 8)
        musicDataBase = max(0, fullAddr - MarioMusicScores.prgAudioBaseAddress)
        offsetTriangle = Int(romByte(hdrOfs + 3))
        offsetSquare1 = Int(romByte(hdrOfs + 4))
        offsetNoise = Int(romByte(hdrOfs + 5))
        noiseLoopbackOfs = offsetNoise

        sq2NoteLenCounter = 1
        sq1NoteLenCounter = 1
        triNoteLenCounter = 1
        noiseBeatLenCounter = 1
        offsetSquare2 = 0
        altRegContentFlag = 0
        triangleHalted = false

        writeMasterControl(0x0B)
        writeMasterControl(0x0F)
    }

    private mutating func startEventMusic(_ eventMask: UInt8) {
        eventMusicBuffer = eventMask
        if eventMask == MarioMusicScores.eventDeathMusic {
            stopSquare1Sfx()
            stopSquare2Sfx(clearBuffer: false)
        }
        if areaMusicBuffer != 0 {
            areaMusicBufferAlt = areaMusicBuffer
        }
        if eventMask == MarioMusicScores.eventTimeRunningOutMusic {
            noteLengthTblAdder = 0x08
        } else if !hurryUpActive {
            noteLengthTblAdder = 0x00
        }
        areaMusicBuffer = 0
        let y = Self.firstSetBitIndex(eventMask, baseY: 0)
        loadHeader(atY: y)
        stepMusicChannels()
    }

    private mutating func startAreaMusic(_ areaMask: UInt8) {
        if areaMask == MarioMusicScores.areaUndergroundMusic {
            stopSquare1Sfx()
        }
        noteLengthTblAdder = hurryUpActive ? 0x08 : 0x00
        groundMusicHeaderOfs = 0x10
        advanceAreaMusicLoop(areaMask)
    }

    private mutating func advanceAreaMusicLoop(_ areaMask: UInt8) {
        eventMusicBuffer = 0
        areaMusicBuffer = areaMask
        let y: Int
        if areaMask == MarioMusicScores.areaGroundMusic {
            groundMusicHeaderOfs += 1
            if groundMusicHeaderOfs == 0x32 {
                groundMusicHeaderOfs = 0x11
            }
            y = groundMusicHeaderOfs
        } else {
            y = Self.firstSetBitIndex(areaMask, baseY: 0x08)
        }
        loadHeader(atY: y)
        stepMusicChannels()
    }

    private mutating func handleMusic() {
        if eventMusicQueue != 0 {
            startEventMusic(eventMusicQueue)
            return
        }
        if areaMusicQueue != 0 {
            startAreaMusic(areaMusicQueue)
            return
        }
        if (eventMusicBuffer | areaMusicBuffer) != 0 {
            stepMusicChannels()
        }
    }

    private mutating func stepMusicChannels() {
        // 1. Square 2 (Lead Melody & Master Phrase End Detector)
        sq2NoteLenCounter &-= 1
        if sq2NoteLenCounter == 0 {
            var b = romByte(musicDataBase + offsetSquare2)
            offsetSquare2 = (offsetSquare2 + 1) & 0xFF
            if b == 0 {
                if eventMusicBuffer == MarioMusicScores.eventTimeRunningOutMusic {
                    if areaMusicBufferAlt != 0 {
                        noteLengthTblAdder = 0x08
                        advanceAreaMusicLoop(areaMusicBufferAlt)
                        return
                    }
                } else if (eventMusicBuffer & MarioMusicScores.eventVictoryMusic) != 0 {
                    startEventMusic(eventMusicBuffer)
                    return
                } else if (areaMusicBuffer & 0x5F) != 0 {
                    advanceAreaMusicLoop(areaMusicBuffer)
                    return
                }
                areaMusicBuffer = 0
                eventMusicBuffer = 0
                triangle.silenceForRest()
                if square1Buffer == 0 { pulse1.writeControl(0x90) }
                if square2Buffer == 0 { pulse2.writeControl(0x90) }
                return
            }

            if (b & 0x80) != 0 {
                sq2NoteLenBuffer = processLengthData(b)
                b = romByte(musicDataBase + offsetSquare2)
                offsetSquare2 = (offsetSquare2 + 1) & 0xFF
            }

            if square2Buffer == 0 {
                let isRest = dumpFreqRegs(channel: 2, noteOffset: b)
                if isRest {
                    sq2EnvelopeCtrl = 0
                    pulse2.writeControl(0x90)
                    pulse2.writeSweep(0x7F)
                } else {
                    let regs = loadMusicControlRegs()
                    sq2EnvelopeCtrl = regs.envStart
                    pulse2.writeControl(regs.ctrl)
                    pulse2.writeSweep(regs.sweep)
                }
            }
            sq2NoteLenCounter = sq2NoteLenBuffer
        }

        if square2Buffer == 0 {
            if sq2EnvelopeCtrl > 0 {
                sq2EnvelopeCtrl -= 1
                pulse2.writeControl(loadMusicEnvelopeByte(sq2EnvelopeCtrl))
            }
            pulse2.writeSweep(0x7F)
        }

        // 2. Square 1 (Harmony / Counterpoint)
        if offsetSquare1 != 0 {
            sq1NoteLenCounter &-= 1
            if sq1NoteLenCounter == 0 {
                var b: UInt8 = 0
                var fetchGuard = 0
                while fetchGuard < 4 {
                    b = romByte(musicDataBase + offsetSquare1)
                    offsetSquare1 = (offsetSquare1 + 1) & 0xFF
                    fetchGuard += 1
                    if b != 0 { break }
                    altRegContentFlag = 0x94
                }
                sq1NoteLenCounter = alternateLengthLookup(b)
                if square1Buffer == 0 {
                    let note = b & 0x3E
                    let isRest = dumpFreqRegs(channel: 1, noteOffset: note)
                    if isRest {
                        sq1EnvelopeCtrl = 0
                        altRegContentFlag = 0
                        pulse1.writeSweep(0x7F)
                        pulse1.writeControl(0x90)
                    } else if altRegContentFlag != 0 {
                        sq1EnvelopeCtrl = 0
                        pulse1.writeControl(0x83)
                        pulse1.writeSweep(altRegContentFlag)
                    } else {
                        let regs = loadMusicControlRegs()
                        sq1EnvelopeCtrl = regs.envStart
                        pulse1.writeSweep(regs.sweep)
                        pulse1.writeControl(regs.ctrl)
                    }
                }
            }

            if square1Buffer == 0 && altRegContentFlag == 0 {
                if sq1EnvelopeCtrl > 0 {
                    sq1EnvelopeCtrl -= 1
                    pulse1.writeControl(loadMusicEnvelopeByte(sq1EnvelopeCtrl))
                }
                pulse1.writeSweep(0x7F)
            }
        }

        // 3. Triangle (32-step Bassline; runs when offsetTriangle == 0 too for Underground unison)
        if !triangleHalted {
            triNoteLenCounter &-= 1
            if triNoteLenCounter == 0 {
                var b = romByte(musicDataBase + offsetTriangle)
                offsetTriangle = (offsetTriangle + 1) & 0xFF
                if b == 0 {
                    triangle.silenceForRest()
                    triangleHalted = true
                } else {
                    var validNote = true
                    if (b & 0x80) != 0 {
                        triNoteLenBuffer = processLengthData(b)
                        triangle.writeControl(0x1F)
                        b = romByte(musicDataBase + offsetTriangle)
                        offsetTriangle = (offsetTriangle + 1) & 0xFF
                        if b == 0 {
                            triangle.silenceForRest()
                            triangleHalted = true
                            validNote = false
                        }
                    }
                    if validNote {
                        let isRest = dumpFreqRegs(channel: 3, noteOffset: b)
                        triNoteLenCounter = triNoteLenBuffer
                        if isRest {
                            triangle.silenceForRest()
                        } else if (eventMusicBuffer & 0x6E) != 0 || (areaMusicBuffer & 0x0A) != 0 {
                            if triNoteLenBuffer >= 0x12 {
                                triangle.writeControl(0xFF)
                            } else if (eventMusicBuffer & MarioMusicScores.eventEndOfCastleMusic) != 0 {
                                triangle.writeControl(0x0F)
                            } else {
                                triangle.writeControl(0x1F)
                            }
                        } else {
                            triangle.writeControl(0x1F)
                        }
                    }
                }
            }
        }

        // 4. Noise (Percussion Loop: Closed Hi-Hat / Low Snare / Open Brushed Cymbal)
        if (areaMusicBuffer & 0xF3) != 0 {
            noiseBeatLenCounter &-= 1
            if noiseBeatLenCounter == 0 {
                var b: UInt8 = 0x01
                var loopGuard = 0
                while loopGuard < 3 {
                    let candidate = romByte(musicDataBase + offsetNoise)
                    offsetNoise = (offsetNoise + 1) & 0xFF
                    if candidate != 0 {
                        b = candidate
                        break
                    }
                    offsetNoise = noiseLoopbackOfs
                    loopGuard += 1
                }
                noiseBeatLenCounter = alternateLengthLookup(b)
                if noiseBuffer == 0 {
                    let beat = b & 0x3E
                    if beat == 0x30 {
                        noise.writeControl(0x01)
                        noise.writePeriod(0x03)
                        noise.writeLength(0x58)
                    } else if beat == 0x20 {
                        noise.writeControl(0x01)
                        noise.writePeriod(0x0C)
                        noise.writeLength(0x18)
                    } else if (beat & 0x10) != 0 {
                        noise.writeControl(0x00)
                        noise.writePeriod(0x03)
                        noise.writeLength(0x18)
                    } else {
                        noise.writeControl(0x10)
                        noise.writePeriod(0x00)
                        noise.writeLength(0x00)
                    }
                }
            }
        }
    }

    // MARK: - Zero-Allocation Sample Buffer Rendering

    @inline(__always)
    private mutating func clockAPUQuarterFrame() {
        pulse1.clockEnvelope()
        pulse2.clockEnvelope()
        triangle.clockLinearCounter()
        noise.clockEnvelope()
    }

    @inline(__always)
    private mutating func clockAPUHalfFrame() {
        pulse1.clockLengthAndSweep()
        pulse2.clockLengthAndSweep()
        triangle.clockLengthCounter()
        noise.clockLengthCounter()
    }

    @discardableResult
    mutating func renderInto(_ output: UnsafeMutablePointer<Float>, count: Int) -> Bool {
        guard count > 0 else { return false }
        let masterGain = isMuted ? 0.0 : Double(max(0.0, min(1.0, volume)))
        var producedNonZero = false

        for i in 0..<count {
            nmiCycleAccum += cyclesPerSample
            if nmiCycleAccum >= Self.cyclesPerNMIFrame {
                nmiCycleAccum -= Self.cyclesPerNMIFrame
                stepSoundEngineFrame()
            }

            apuStepCycleAccum += cyclesPerSample
            if apuStepCycleAccum >= Self.cyclesPerAPUStep {
                apuStepCycleAccum -= Self.cyclesPerAPUStep
                apuStepIndex = (apuStepIndex + 1) % 5
                if apuStepIndex != 3 {
                    clockAPUQuarterFrame()
                }
                if apuStepIndex == 1 || apuStepIndex == 4 {
                    clockAPUHalfFrame()
                }
            }

            let p1 = pulse1.sampleOutput(cyclesPerSample: cyclesPerSample)
            let p2 = pulse2.sampleOutput(cyclesPerSample: cyclesPerSample)
            let tri = triangle.sampleOutput(cyclesPerSample: cyclesPerSample)
            let noi = noise.sampleOutput(cyclesPerSample: cyclesPerSample)
            let dmc = Double(dacCounter)

            // Authentic 2A03 non-linear resistor-ladder DAC mix equations
            let pulseSum = p1 + p2
            let pulseDAC = (pulseSum > 1e-9) ? (95.88 / ((8128.0 / pulseSum) + 100.0)) : 0.0

            let tndInv = (tri / 8227.0) + (noi / 12241.0) + (dmc / 22638.0)
            let tndDAC = (tndInv > 1e-12) ? (159.79 / ((1.0 / tndInv) + 100.0)) : 0.0

            let rawMix = (pulseDAC + tndDAC) * 1.95

            // 37 Hz 1st-order high-pass filter (removes unipolar DAC DC offset)
            let hpfOut = hpfCoeff * (hpfPrevOutput + rawMix - hpfPrevInput)
            hpfPrevInput = rawMix
            hpfPrevOutput = hpfOut

            // 14 kHz 1st-order NES analog RCA low-pass filter
            lpfState += lpfAlpha * (hpfOut - lpfState)

            if masterGain <= 0.0 {
                output[i] = 0.0
            } else {
                var scaled = lpfState * masterGain
                // Smooth soft-knee ceiling inside [-0.96, 0.96] guaranteeing zero hard clipping
                let absVal = abs(scaled)
                if absVal > 0.80 {
                    let excess = absVal - 0.80
                    let compressed = 0.80 + 0.16 * (excess / (excess + 0.16))
                    scaled = scaled >= 0.0 ? compressed : -compressed
                }
                let finalSample = Float(max(-0.98, min(0.98, scaled)))
                output[i] = finalSample
                if abs(finalSample) > 1e-5 {
                    producedNonZero = true
                }
            }
        }
        return producedNonZero
    }
}

// MARK: - Public Real-Time & Headless NES 2A03 Audio Engine

public final class NESAudioEngine: @unchecked Sendable {
    private let sampleRate: Double
    private let headless: Bool
    private let coreLock: OSAllocatedUnfairLock<NES2A03Core>
    private let lifecycleLock = NSLock()
    private var audioEngine: AVAudioEngine?
    private var sourceNode: AVAudioSourceNode?

    public var volume: Float {
        get {
            coreLock.withLockUnchecked { $0.volume }
        }
        set {
            let clamped = max(0.0, min(1.0, newValue))
            coreLock.withLockUnchecked { $0.volume = clamped }
        }
    }

    public var isMuted: Bool {
        get {
            coreLock.withLockUnchecked { $0.isMuted }
        }
        set {
            coreLock.withLockUnchecked { $0.isMuted = newValue }
        }
    }

    public init(sampleRate: Double = 44_100, headless: Bool = false) {
        let validRate = max(8_000.0, sampleRate)
        self.sampleRate = validRate
        self.headless = headless
        self.coreLock = OSAllocatedUnfairLock(uncheckedState: NES2A03Core(sampleRate: validRate))
    }

    deinit {
        stopLiveAudio()
    }

    public func startLiveAudio() throws {
        // Strict background silence guarantee when headless or running automated --self-test
        guard !headless, !CommandLine.arguments.contains("--self-test") else {
            return
        }

        lifecycleLock.lock()
        defer { lifecycleLock.unlock() }

        if let existing = audioEngine, existing.isRunning {
            return
        }

        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2) else {
            throw NSError(
                domain: "NESAudioEngine",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "Failed to create stereo Float32 AVAudioFormat at \(sampleRate) Hz"]
            )
        }

        let lockRef = self.coreLock
        let node = AVAudioSourceNode(format: format) { isSilence, _, frameCount, audioBufferList -> OSStatus in
            let ablPointer = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let frames = Int(frameCount)
            guard frames > 0, let firstBuffer = ablPointer.first, let firstData = firstBuffer.mData else {
                isSilence.pointee = ObjCBool(true)
                return OSStatus(0)
            }

            let byteCount = frames * MemoryLayout<Float>.stride
            let primaryPtr = firstData.assumingMemoryBound(to: Float.self)
            let hasSignal = lockRef.withLockUnchecked { core in
                core.renderInto(primaryPtr, count: frames)
            }

            if !hasSignal {
                memset(firstData, 0, byteCount)
                isSilence.pointee = ObjCBool(true)
            }

            if ablPointer.count > 1 {
                for idx in 1..<ablPointer.count {
                    if let dst = ablPointer[idx].mData {
                        dst.copyMemory(from: firstData, byteCount: byteCount)
                    }
                }
            }

            return OSStatus(0)
        }

        let engine = AVAudioEngine()
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        engine.prepare()
        try engine.start()

        self.sourceNode = node
        self.audioEngine = engine
    }

    public func stopLiveAudio() {
        lifecycleLock.lock()
        defer { lifecycleLock.unlock() }

        if let engine = audioEngine {
            if engine.isRunning {
                engine.stop()
            }
            if let node = sourceNode {
                engine.detach(node)
            }
        }
        sourceNode = nil
        audioEngine = nil
    }

    public func setTrack(_ track: AudioTrack, hurryUp: Bool = false) {
        coreLock.withLockUnchecked { core in
            core.setTrack(track, hurryUp: hurryUp)
        }
    }

    public func triggerSFX(_ sfx: SoundEffect) {
        coreLock.withLockUnchecked { core in
            core.triggerSFX(sfx)
        }
    }

    public func renderSamples(count: Int) -> [Float] {
        guard count > 0 else { return [] }
        return [Float](unsafeUninitializedCapacity: count) { buffer, initializedCount in
            if let baseAddress = buffer.baseAddress {
                _ = coreLock.withLockUnchecked { core in
                    core.renderInto(baseAddress, count: count)
                }
            }
            initializedCount = count
        }
    }

    public static func verifyAllAudioHeadless() -> [AudioDiagnosticReport] {
        let sr = 44_100.0
        let bgmDuration = 2.0
        let sfxDuration = 0.6
        let bgmSamplesCount = Int(sr * bgmDuration)
        let sfxSamplesCount = Int(sr * sfxDuration)

        var reports: [AudioDiagnosticReport] = []
        reports.reserveCapacity(AudioTrack.allCases.count + SoundEffect.allCases.count)

        for track in AudioTrack.allCases where track != .none {
            let engine = NESAudioEngine(sampleRate: sr, headless: true)
            engine.setTrack(track, hurryUp: false)
            let samples = engine.renderSamples(count: bgmSamplesCount)
            reports.append(evaluateSamples(name: track.rawValue, category: "BGM", duration: bgmDuration, samples: samples))
        }

        for sfx in SoundEffect.allCases {
            let engine = NESAudioEngine(sampleRate: sr, headless: true)
            engine.triggerSFX(sfx)
            let samples = engine.renderSamples(count: sfxSamplesCount)
            reports.append(evaluateSamples(name: sfx.rawValue, category: "SFX", duration: sfxDuration, samples: samples))
        }

        return reports
    }

    public static func verifyHurryUpAudioHeadless() -> [AudioDiagnosticReport] {
        let sr = 44_100.0
        let duration = 2.0
        let count = Int(sr * duration)
        let hurryTracks: [AudioTrack] = [.overworld, .underground, .underwater, .castle, .starman]
        return hurryTracks.map { track in
            let engine = NESAudioEngine(sampleRate: sr, headless: true)
            engine.setTrack(track, hurryUp: true)
            let samples = engine.renderSamples(count: count)
            return evaluateSamples(name: "\(track.rawValue)_hurry", category: "HURRY", duration: duration, samples: samples)
        }
    }

    private static func evaluateSamples(
        name: String,
        category: String,
        duration: Double,
        samples: [Float]
    ) -> AudioDiagnosticReport {
        guard !samples.isEmpty else {
            return AudioDiagnosticReport(
                name: name,
                category: category,
                durationSeconds: duration,
                rmsAmplitude: 0,
                peakAmplitude: 0,
                zeroCrossings: 0,
                clippedSamples: 0,
                passed: false
            )
        }

        var sumSquares = 0.0
        var peak = 0.0
        var zeroCrossings = 0
        var clipped = 0

        var prev = Double(samples[0])
        for i in 0..<samples.count {
            let s = Double(samples[i])
            sumSquares += s * s
            let absS = abs(s)
            if absS > peak {
                peak = absS
            }
            if absS >= 0.999 {
                clipped += 1
            }
            if i > 0 {
                if (prev < 0.0 && s >= 0.0) || (prev >= 0.0 && s < 0.0) {
                    zeroCrossings += 1
                }
                prev = s
            }
        }

        let rms = sqrt(sumSquares / Double(samples.count))
        let passed = (rms > 0.005) && (peak <= 1.0) && (clipped == 0) && (zeroCrossings > 0)

        return AudioDiagnosticReport(
            name: name,
            category: category,
            durationSeconds: duration,
            rmsAmplitude: rms,
            peakAmplitude: peak,
            zeroCrossings: zeroCrossings,
            clippedSamples: clipped,
            passed: passed
        )
    }
}
