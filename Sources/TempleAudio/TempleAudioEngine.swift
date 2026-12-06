import Foundation
import AVFoundation
import AudioToolbox
import os
import TempleCore

// M10 EXCLUSIVE FILE: TempleAudioEngine.swift
// Real-time zero-allocation AVAudioEngine Forest Temple DSP synthesizer (Oslo Albet 2009 inspired):
// - 16-Bar (256-step) Multi-Section Narrative Compositions for both Sanctuary (Title/Map) & Chamber (Gameplay)
// - Physical-modeled Concert Rosewood Marimba (mallet bar pitch-settle + arch-carved 3.99x mode + gourd octave + yarn thud)
// - Delicate Temple Gourd Kalimba / Crystal Harp counter-melodies
// - Deep Plucked Temple Contrabass / Bass Marimba anchoring the subterranean Dorian/Aeolian groove
// - Expressive Solo Bamboo Shakuhachi / Panpipe Lead (legato portamento, air-jet chiff, phrased breathing & delayed vibrato)
// - Subdued Low-Pass Sanctuary Choir/String Fifth Pad (slow natural breathing, zero organ buzz)
// - Authentic Tribal Percussion Ensemble (Udu water-clay pot bend, warm Djembe skin, hollow bamboo woodblock & silky seed shaker)
// - True Schroeder Stereo Cavern Reverb (pre-delay + 4 parallel damped comb filters + 2 series allpass diffusers per channel)
// - All 14 D-Dorian/Pentatonic consonant procedural SFX voices with retrigger protection & rational soft-knee ceiling (< 0.90 peak)
// - Strictly silent during CLI / automated tests / --self-test (`enableHardwareOutput: false`).

public struct TempleAudioCheckReport: Sendable, Codable, Equatable {
    public var name: String
    public var category: String
    public var durationSeconds: Double
    public var rmsAmplitude: Double
    public var peakAmplitude: Double
    public var clippedSamples: Int
    public var passed: Bool

    public init(
        name: String,
        category: String,
        durationSeconds: Double,
        rmsAmplitude: Double,
        peakAmplitude: Double,
        clippedSamples: Int,
        passed: Bool
    ) {
        self.name = name
        self.category = category
        self.durationSeconds = durationSeconds
        self.rmsAmplitude = rmsAmplitude
        self.peakAmplitude = peakAmplitude
        self.clippedSamples = clippedSamples
        self.passed = passed
    }
}

// MARK: - Immutable 16-Bar (256-Step) Forest Temple Musical Score Tables (D Minor / Dorian / Phrygian Turnaround)

private enum TempleScoreTables {
    static let twoPi: Double = 2.0 * Double.pi
    static let totalSteps: Int = 256 // 16 bars * 16 sixteenth-notes

    // Precomputed MIDI 0...127 -> Hz lookup table (zero runtime pow() on audio thread)
    static let midiHz: [Double] = (0..<128).map { note in
        440.0 * Foundation.pow(2.0, (Double(note) - 69.0) / 12.0)
    }

    // =========================================================================
    // 1. SANCTUARY THEME (Title Screen & 32-Node Temple Map) — 94 BPM (~40.85s 16-bar loop)
    // Mystical ancient mossy sanctuary: Plucked Contrabass + Rosewood Marimba + Solo Shakuhachi Flute + Udu
    // =========================================================================
    static let sanctuaryStepSeconds: Double = 60.0 / (94.0 * 4.0) // 0.159574s per 16th

    // 16 bars of Rosewood Marimba (MIDI notes: D4=62, E4=64, F4=65, G4=67, A4=69, Bb4=70, C5=72, D5=74, E5=76)
    static let sanctuaryMarimba: [UInt8] = [
        // Section A (Bars 1-4): Ancient Portal — Dm9 -> Bbmaj7 -> Gm7 -> Asus4/A
        62,  0, 69,  0, 65,  0, 72, 69,  64,  0, 69,  0, 65,  0, 62,  0,
        58,  0, 65,  0, 69,  0, 74, 72,  69,  0, 65,  0, 62,  0, 58,  0,
        55,  0, 62,  0, 65,  0, 70, 69,  67,  0, 65,  0, 62,  0, 58,  0,
        57,  0, 64,  0, 67,  0, 69, 72,  69,  0, 67,  0, 64,  0, 61,  0,

        // Section B (Bars 5-8): Whisper of Vines — Solo Flute enters over interlocking marimba
        62,  0, 65, 69,  74,  0, 72, 69,  65,  0, 69,  0, 64,  0, 62,  0,
        60,  0, 64, 67,  72,  0, 69, 67,  64,  0, 67,  0, 60,  0, 64,  0,
        58,  0, 62, 65,  70,  0, 69, 65,  62,  0, 65,  0, 58,  0, 62,  0,
        57,  0, 64, 69,  67,  0, 64, 62,  61,  0, 64, 67,  69,  0, 64,  0,

        // Section C (Bars 9-12): Sacred Fire & Water — Fmaj7 -> C6 -> Gm9 -> A7sus4/A7b9
        65,  0, 69, 72,  76,  0, 74, 72,  69,  0, 72,  0, 65,  0, 69,  0,
        60,  0, 67, 72,  74,  0, 72, 67,  64,  0, 67,  0, 60,  0, 64,  0,
        55,  0, 62, 67,  70,  0, 69, 67,  65,  0, 62,  0, 58,  0, 62,  0,
        57,  0, 64, 69,  70,  0, 69, 67,  64,  0, 61, 64,  69,  0, 67, 64,

        // Section D (Bars 13-16): Temple Echoes & Turnaround — Dm9 -> Gm7 -> Bbmaj7 -> A7sus4
        62,  0, 69, 74,  72,  0, 69, 65,  64,  0, 69, 72,  69,  0, 65,  0,
        55,  0, 62, 69,  70,  0, 67, 65,  62,  0, 65, 67,  65,  0, 62,  0,
        58,  0, 65, 69,  74,  0, 72, 69,  65,  0, 69, 72,  74,  0, 69,  0,
        57,  0, 64, 69,  67,  0, 64, 61,  62,  0, 65, 69,  64,  0, 60,  0
    ]

    // Kalimba / Crystal Harp upper droplets
    static let sanctuaryKalimba: [UInt8] = [
        // Bars 1-4
         0,  0,  0, 74,   0,  0,  0,  0,   0,  0, 76,  0,   0, 72,  0,  0,
         0,  0,  0, 74,   0,  0,  0,  0,   0,  0, 77,  0,   0, 74,  0,  0,
         0,  0,  0, 70,   0,  0,  0,  0,   0,  0, 74,  0,   0, 69,  0,  0,
         0,  0,  0, 72,   0,  0,  0,  0,   0,  0, 69,  0,   0, 73,  0,  0,
        // Bars 5-8
         0,  0, 74,  0,   0,  0, 76,  0,   0,  0, 72,  0,   0,  0, 69,  0,
         0,  0, 72,  0,   0,  0, 76,  0,   0,  0, 74,  0,   0,  0, 72,  0,
         0,  0, 74,  0,   0,  0, 77,  0,   0,  0, 74,  0,   0,  0, 70,  0,
         0,  0, 76,  0,   0,  0, 74,  0,   0,  0, 73,  0,   0,  0, 69,  0,
        // Bars 9-12
         0, 77,  0,  0,   0, 81,  0,  0,   0, 76,  0,  0,   0, 72,  0,  0,
         0, 76,  0,  0,   0, 79,  0,  0,   0, 74,  0,  0,   0, 72,  0,  0,
         0, 74,  0,  0,   0, 77,  0,  0,   0, 70,  0,  0,   0, 69,  0,  0,
         0, 76,  0,  0,   0, 74,  0,  0,   0, 73,  0,  0,   0, 76,  0,  0,
        // Bars 13-16
         0,  0, 81,  0,   0, 76,  0,  0,   0,  0, 74,  0,   0, 72,  0, 69,
         0,  0, 79,  0,   0, 74,  0,  0,   0,  0, 70,  0,   0, 69,  0, 67,
         0,  0, 77,  0,   0, 76,  0,  0,   0,  0, 74,  0,   0, 72,  0, 69,
         0,  0, 76,  0,   0, 73,  0,  0,   0,  0, 74,  0,   0, 69,  0,  0
    ]

    // Deep Plucked Contrabass (D2=38, E2=40, F2=41, G2=43, A2=45, Bb2=46, C3=48, D3=50)
    static let sanctuaryBass: [UInt8] = [
        // Bars 1-4
        38, 0, 0, 0,  0, 0, 50, 0,  38, 0, 0, 45,  0, 0, 41, 0,
        46, 0, 0, 0,  0, 0, 50, 0,  46, 0, 0, 41,  0, 0, 43, 0,
        43, 0, 0, 0,  0, 0, 50, 0,  43, 0, 0, 46,  0, 0, 43, 0,
        45, 0, 0, 0,  0, 0, 52, 0,  45, 0, 0, 43,  0, 0, 40, 0,
        // Bars 5-8
        38, 0, 0, 50, 0, 0, 45, 0,  38, 0, 0, 0,  41, 0, 45, 0,
        48, 0, 0, 43, 0, 0, 48, 0,  48, 0, 0, 0,  43, 0, 40, 0,
        46, 0, 0, 41, 0, 0, 46, 0,  43, 0, 0, 0,  41, 0, 43, 0,
        45, 0, 0, 40, 0, 0, 45, 0,  45, 0, 43, 0, 40, 0, 45, 0,
        // Bars 9-12
        41, 0, 0, 48, 0, 0, 53, 0,  41, 0, 0, 48,  0, 0, 45, 0,
        48, 0, 0, 43, 0, 0, 52, 0,  48, 0, 0, 43,  0, 0, 40, 0,
        43, 0, 0, 50, 0, 0, 46, 0,  43, 0, 0, 41,  0, 0, 43, 0,
        45, 0, 0, 52, 0, 0, 46, 0,  45, 0, 0, 40,  0, 43, 45, 0,
        // Bars 13-16
        38, 0, 0, 45, 0, 0, 50, 0,  38, 0, 0, 45,  0, 0, 41, 0,
        43, 0, 0, 50, 0, 0, 46, 0,  43, 0, 0, 41,  0, 0, 43, 0,
        46, 0, 0, 41, 0, 0, 46, 0,  48, 0, 0, 43,  0, 0, 48, 0,
        45, 0, 0, 52, 0, 0, 45, 0,  38, 0, 0, 45,  0, 0,  0, 0
    ]

    // Solo Bamboo Shakuhachi Flute: (note MIDI, duration in 16th steps; 0 = rest/continue)
    static let sanctuaryFluteNotes: [UInt8] = [
        // Bars 1-4: Gentle introductory breath motif in Bar 2 & Bar 4
         0, 0, 0, 0,  0, 0, 0, 0,   0, 0, 0, 0,   0, 0, 0, 0,
        69, 0, 0, 0, 74, 0, 0, 0,  72, 0, 0, 0,  69, 0, 0, 0,
         0, 0, 0, 0,  0, 0, 0, 0,   0, 0, 0, 0,   0, 0, 0, 0,
        67, 0, 0, 0, 65, 0, 64, 0, 69, 0, 0, 0,   0, 0, 0, 0,
        // Bars 5-8: Main Forest Sanctuary Theme
        74, 0, 0, 0, 76, 0, 77, 0, 76, 0, 0, 0,  72, 0, 69, 0,
        72, 0, 0, 0, 74, 0, 72, 0, 67, 0, 0, 0,   0, 0, 0, 0,
        70, 0, 0, 0, 74, 0, 72, 0, 69, 0, 0, 0,  65, 0, 67, 0,
        69, 0, 0, 0, 67, 0, 64, 0, 69, 0, 0, 0,   0, 0, 0, 0,
        // Bars 9-12: Soaring Canopy Arch
        77, 0, 0, 0, 76, 0, 74, 0, 72, 0, 0, 0,  69, 0, 72, 0,
        76, 0, 0, 0, 74, 0, 72, 0, 79, 0, 0, 0,   0, 0, 0, 0,
        74, 0, 0, 0, 70, 0, 69, 0, 67, 0, 0, 0,  65, 0, 67, 0,
        69, 0, 0, 0, 70, 0, 69, 0, 73, 0, 0, 0,   0, 0, 0, 0,
        // Bars 13-16: Peaceful Return
        74, 0, 0, 0, 69, 0, 72, 0, 69, 0, 0, 0,  65, 0, 64, 0,
        67, 0, 0, 0, 65, 0, 62, 0, 65, 0, 0, 0,   0, 0, 0, 0,
        70, 0, 0, 0, 69, 0, 65, 0, 72, 0, 0, 0,  69, 0, 67, 0,
        69, 0, 0, 0, 64, 0, 0, 0,  62, 0, 0, 0,   0, 0, 0, 0
    ]

    static let sanctuaryFluteDurations: [UInt8] = [
         0, 0, 0, 0,  0, 0, 0, 0,   0, 0, 0, 0,   0, 0, 0, 0,
         4, 0, 0, 0,  4, 0, 0, 0,   4, 0, 0, 0,   4, 0, 0, 0,
         0, 0, 0, 0,  0, 0, 0, 0,   0, 0, 0, 0,   0, 0, 0, 0,
         4, 0, 0, 0,  2, 0, 2, 0,   5, 0, 0, 0,   0, 0, 0, 0,

         4, 0, 0, 0,  2, 0, 2, 0,   4, 0, 0, 0,   2, 0, 2, 0,
         4, 0, 0, 0,  2, 0, 2, 0,   5, 0, 0, 0,   0, 0, 0, 0,
         4, 0, 0, 0,  2, 0, 2, 0,   4, 0, 0, 0,   2, 0, 2, 0,
         4, 0, 0, 0,  2, 0, 2, 0,   5, 0, 0, 0,   0, 0, 0, 0,

         4, 0, 0, 0,  2, 0, 2, 0,   4, 0, 0, 0,   2, 0, 2, 0,
         4, 0, 0, 0,  2, 0, 2, 0,   5, 0, 0, 0,   0, 0, 0, 0,
         4, 0, 0, 0,  2, 0, 2, 0,   4, 0, 0, 0,   2, 0, 2, 0,
         4, 0, 0, 0,  2, 0, 2, 0,   5, 0, 0, 0,   0, 0, 0, 0,

         4, 0, 0, 0,  2, 0, 2, 0,   4, 0, 0, 0,   2, 0, 2, 0,
         4, 0, 0, 0,  2, 0, 2, 0,   5, 0, 0, 0,   0, 0, 0, 0,
         4, 0, 0, 0,  2, 0, 2, 0,   4, 0, 0, 0,   2, 0, 2, 0,
         4, 0, 0, 0,  4, 0, 0, 0,   6, 0, 0, 0,   0, 0, 0, 0
    ]

    // Drum codes: 0=rest, 1=Udu water-clay pot bass, 2=Djembe warm skin, 3=Bamboo woodblock, 4=Seed shaker
    static let sanctuaryDrums: [UInt8] = [
        // 4-bar pattern repeated across 16 bars with organic Bar-4/8/12/16 turnaround fills
        1, 0, 4, 0,  2, 0, 4, 0,  0, 4, 2, 0,  4, 0, 2, 4,
        1, 0, 4, 0,  2, 0, 4, 1,  0, 4, 2, 0,  3, 0, 4, 0,
        1, 0, 4, 0,  2, 0, 4, 0,  1, 0, 2, 4,  0, 4, 2, 0,
        1, 0, 4, 2,  0, 4, 2, 0,  3, 0, 4, 2,  1, 2, 3, 4
    ]

    // Warm Choir/String Pad roots & fifths per bar (16 bars)
    static let sanctuaryPadRoots: [UInt8] = [
        50, 46, 55, 57,  50, 48, 46, 57,  53, 48, 55, 57,  50, 55, 46, 57
    ]
    static let sanctuaryPadFifths: [UInt8] = [
        57, 53, 62, 64,  57, 55, 53, 64,  60, 55, 62, 64,  57, 62, 53, 64
    ]

    // =========================================================================
    // 2. CHAMBER THEME (32 Cooperative Puzzle Levels) — 114 BPM (~33.68s 16-bar loop)
    // Hypnotic, agile Oslo Albet Forest Temple puzzle groove:
    // Interlocking Rosewood Marimba ostinato + Syncopated Contrabass + Tribal Udu/Djembe + Mysterious Panpipe
    // =========================================================================
    static let chamberStepSeconds: Double = 60.0 / (114.0 * 4.0) // 0.131579s per 16th

    static let chamberMarimba: [UInt8] = [
        // Section A (Bars 1-4): Iconic D-Dorian Interlocking Temple Ostinato
        62,  0, 65, 69,  67,  0, 72, 69,  65,  0, 64, 65,  69, 67, 65, 64,
        62,  0, 65, 70,  69,  0, 67, 65,  64,  0, 60, 64,  67, 69, 67, 64,
        62,  0, 65, 69,  74,  0, 72, 69,  67,  0, 65, 67,  70, 69, 67, 65,
        69,  0, 67, 64,  69, 67, 64, 61,  62,  0, 65, 69,  67, 65, 64, 60,

        // Section B (Bars 5-8): Dual-Element Counterpoint (Flute weaves above crisp wooden marimba)
        62, 69,  0, 65,  62, 69,  0, 72,  62, 69,  0, 65,  64, 67, 69, 64,
        60, 67,  0, 64,  60, 67,  0, 72,  60, 67,  0, 64,  62, 65, 67, 64,
        58, 65,  0, 62,  58, 65,  0, 70,  55, 62,  0, 65,  67, 69, 67, 65,
        57, 64,  0, 69,  67, 64,  0, 61,  62, 65, 69, 72,  69, 67, 65, 64,

        // Section C (Bars 9-12): Subterranean Mystery Bridge (Gm7 -> Dm/F -> Bbmaj7 -> A7b9 Phrygian)
        67,  0, 70, 74,  72,  0, 70, 67,  65,  0, 67, 70,  69, 67, 65, 62,
        65,  0, 69, 74,  72,  0, 69, 65,  64,  0, 65, 69,  67, 65, 64, 62,
        58,  0, 62, 65,  70,  0, 69, 65,  64,  0, 67, 70,  69, 67, 65, 64,
        57,  0, 61, 64,  69,  0, 70, 69,  67,  0, 64, 61,  64, 67, 69, 73,

        // Section D (Bars 13-16): Cooperative Sprint & Seamless Resolution
        74,  0, 69, 65,  72,  0, 69, 65,  70,  0, 67, 65,  69, 67, 65, 64,
        62,  0, 65, 69,  72,  0, 74, 72,  69,  0, 67, 64,  60, 64, 67, 69,
        70,  0, 67, 62,  69,  0, 65, 62,  67,  0, 64, 60,  65, 64, 62, 58,
        57,  0, 64, 69,  67, 65, 64, 61,  62, 65, 69, 74,  72, 69, 65, 64
    ]

    static let chamberKalimba: [UInt8] = [
        // Bars 1-4
         0, 74,  0,  0,   0, 76,  0,  0,   0, 74,  0,  0,  72,  0, 69,  0,
         0, 74,  0,  0,   0, 77,  0,  0,   0, 76,  0,  0,  72,  0, 67,  0,
         0, 77,  0,  0,   0, 76,  0,  0,   0, 79,  0,  0,  74,  0, 69,  0,
         0, 76,  0, 72,   0, 73,  0, 69,   0, 74,  0, 76,   0, 72,  0, 69,
        // Bars 5-8
         0,  0, 74,  0,   0,  0, 76,  0,   0,  0, 77,  0,   0, 72,  0,  0,
         0,  0, 72,  0,   0,  0, 76,  0,   0,  0, 74,  0,   0, 67,  0,  0,
         0,  0, 70,  0,   0,  0, 74,  0,   0,  0, 70,  0,   0, 69,  0,  0,
         0,  0, 73,  0,   0,  0, 76,  0,   0,  0, 74,  0,   0, 69,  0,  0,
        // Bars 9-12
         0, 79,  0,  0,   0, 77,  0,  0,   0, 74,  0,  0,   0, 70,  0,  0,
         0, 77,  0,  0,   0, 76,  0,  0,   0, 72,  0,  0,   0, 69,  0,  0,
         0, 74,  0,  0,   0, 77,  0,  0,   0, 76,  0,  0,   0, 70,  0,  0,
         0, 73,  0,  0,   0, 76,  0,  0,   0, 79,  0,  0,   0, 81,  0,  0,
        // Bars 13-16
        81,  0,  0, 77,   0,  0, 76,  0,  74,  0,  0, 72,   0, 69,  0,  0,
        74,  0,  0, 76,   0,  0, 79,  0,  76,  0,  0, 72,   0, 67,  0,  0,
        74,  0,  0, 70,   0,  0, 72,  0,  72,  0,  0, 69,   0, 65,  0,  0,
        73,  0,  0, 76,   0,  0, 73,  0,  74,  0,  0, 81,   0, 74,  0,  0
    ]

    static let chamberBass: [UInt8] = [
        // Bars 1-4: Syncopated agile D-Dorian contrabass groove
        38, 0, 0, 38,  0, 0, 48, 0,  38, 0, 41, 0,  43, 0, 45, 0,
        38, 0, 0, 38,  0, 0, 46, 0,  48, 0, 0, 48,  43, 0, 48, 0,
        41, 0, 0, 41,  0, 0, 48, 0,  43, 0, 0, 43,  46, 0, 43, 0,
        45, 0, 0, 45,  43, 0, 40, 0, 38, 0, 41, 0,  43, 0, 45, 0,
        // Bars 5-8
        38, 0, 50, 0,  38, 0, 45, 0,  38, 0, 50, 0,  41, 0, 45, 0,
        48, 0, 55, 0,  48, 0, 43, 0,  48, 0, 55, 0,  43, 0, 48, 0,
        46, 0, 53, 0,  46, 0, 41, 0,  43, 0, 50, 0,  43, 0, 46, 0,
        45, 0, 52, 0,  45, 0, 40, 0,  38, 0, 45, 0,  50, 0, 45, 0,
        // Bars 9-12
        43, 0, 0, 43,  50, 0, 46, 0,  43, 0, 0, 43,  41, 0, 43, 0,
        41, 0, 0, 41,  48, 0, 45, 0,  41, 0, 0, 41,  40, 0, 41, 0,
        46, 0, 0, 46,  41, 0, 46, 0,  40, 0, 0, 40,  43, 0, 46, 0,
        45, 0, 0, 45,  46, 0, 45, 0,  43, 0, 40, 0,  45, 0, 49, 0,
        // Bars 13-16
        38, 0, 0, 45,  48, 0, 45, 0,  46, 0, 0, 43,  45, 0, 41, 0,
        38, 0, 0, 45,  48, 0, 50, 0,  48, 0, 0, 43,  48, 0, 43, 0,
        43, 0, 0, 46,  41, 0, 45, 0,  40, 0, 0, 43,  41, 0, 46, 0,
        45, 0, 0, 40,  43, 0, 45, 0,  38, 0, 45, 0,  50, 0, 45, 0
    ]

    static let chamberFluteNotes: [UInt8] = [
        // Bars 1-4: Sparse mysterious temple call in Bar 2 & Bar 4
         0, 0, 0, 0,  0, 0, 0, 0,   0, 0, 0, 0,   0, 0, 0, 0,
        74, 0, 0, 76, 77, 0, 74, 0, 72, 0, 0, 0,   0, 0, 0, 0,
         0, 0, 0, 0,  0, 0, 0, 0,   0, 0, 0, 0,   0, 0, 0, 0,
        69, 0, 70, 0, 69, 0, 67, 0, 69, 0, 0, 0,   0, 0, 0, 0,
        // Bars 5-8: Full Iconic Forest Temple Stage Melody
        74, 0, 0, 76, 77, 0, 76, 0, 72, 0, 69, 0,  0, 0, 0, 0,
        72, 0, 0, 74, 76, 0, 72, 0, 67, 0, 0, 0,   0, 0, 0, 0,
        70, 0, 0, 72, 74, 0, 70, 0, 69, 0, 67, 0, 65, 0, 67, 0,
        69, 0, 0, 0,  73, 0, 74, 0, 69, 0, 0, 0,   0, 0, 0, 0,
        // Bars 9-12: Tense Subterranean Bridge
        79, 0, 0, 77, 74, 0, 70, 0, 74, 0, 0, 0,   0, 0, 0, 0,
        77, 0, 0, 76, 74, 0, 69, 0, 72, 0, 0, 0,   0, 0, 0, 0,
        70, 0, 0, 74, 72, 0, 70, 0, 67, 0, 70, 0, 69, 0, 67, 0,
        69, 0, 0, 0,  70, 0, 69, 0, 73, 0, 0, 0,   0, 0, 0, 0,
        // Bars 13-16: Climax & Resolution
        81, 0, 0, 79, 77, 0, 76, 0, 74, 0, 72, 0, 69, 0, 0, 0,
        74, 0, 0, 76, 77, 0, 79, 0, 76, 0, 72, 0, 67, 0, 0, 0,
        70, 0, 74, 0, 69, 0, 72, 0, 67, 0, 69, 0, 65, 0, 64, 0,
        69, 0, 0, 0,  67, 0, 64, 0, 62, 0, 0, 0,   0, 0, 0, 0
    ]

    static let chamberFluteDurations: [UInt8] = [
         0, 0, 0, 0,  0, 0, 0, 0,   0, 0, 0, 0,   0, 0, 0, 0,
         3, 0, 0, 1,  2, 0, 2, 0,   4, 0, 0, 0,   0, 0, 0, 0,
         0, 0, 0, 0,  0, 0, 0, 0,   0, 0, 0, 0,   0, 0, 0, 0,
         2, 0, 2, 0,  2, 0, 2, 0,   4, 0, 0, 0,   0, 0, 0, 0,

         3, 0, 0, 1,  2, 0, 2, 0,   2, 0, 3, 0,   0, 0, 0, 0,
         3, 0, 0, 1,  2, 0, 2, 0,   4, 0, 0, 0,   0, 0, 0, 0,
         3, 0, 0, 1,  2, 0, 2, 0,   2, 0, 2, 0,   2, 0, 2, 0,
         4, 0, 0, 0,  2, 0, 2, 0,   4, 0, 0, 0,   0, 0, 0, 0,

         3, 0, 0, 1,  2, 0, 2, 0,   4, 0, 0, 0,   0, 0, 0, 0,
         3, 0, 0, 1,  2, 0, 2, 0,   4, 0, 0, 0,   0, 0, 0, 0,
         3, 0, 0, 1,  2, 0, 2, 0,   2, 0, 2, 0,   2, 0, 2, 0,
         4, 0, 0, 0,  2, 0, 2, 0,   5, 0, 0, 0,   0, 0, 0, 0,

         3, 0, 0, 1,  2, 0, 2, 0,   2, 0, 2, 0,   3, 0, 0, 0,
         3, 0, 0, 1,  2, 0, 2, 0,   2, 0, 2, 0,   3, 0, 0, 0,
         2, 0, 2, 0,  2, 0, 2, 0,   2, 0, 2, 0,   2, 0, 2, 0,
         4, 0, 0, 0,  2, 0, 2, 0,   5, 0, 0, 0,   0, 0, 0, 0
    ]

    static let chamberDrums: [UInt8] = [
        1, 4, 2, 4,  3, 4, 2, 1,  1, 4, 2, 4,  3, 2, 4, 2,
        1, 4, 2, 1,  3, 4, 2, 4,  1, 2, 4, 2,  3, 4, 2, 3,
        1, 4, 2, 4,  3, 4, 1, 2,  1, 4, 2, 4,  3, 4, 2, 4,
        1, 2, 4, 1,  3, 4, 2, 1,  3, 2, 4, 2,  1, 3, 2, 4
    ]

    static let chamberPadRoots: [UInt8] = [
        50, 48, 53, 57,  50, 48, 46, 57,  55, 53, 46, 57,  50, 48, 55, 57
    ]
    static let chamberPadFifths: [UInt8] = [
        57, 55, 60, 64,  57, 55, 53, 64,  62, 60, 53, 64,  57, 55, 62, 64
    ]
}

// MARK: - Zero-Allocation PRNG & Pre-Allocated Schroeder Stereo Temple Cavern Reverb

private struct FastXorShift32: Sendable {
    var state: UInt32 = 0x6D2B_79F5

    @inline(__always)
    mutating func nextBipolar() -> Double {
        var x = state
        x ^= x << 13
        x ^= x >> 17
        x ^= x << 5
        if x == 0 { x = 0x6D2B_79F5 }
        state = x
        return (Double(x) * (1.0 / 2_147_483_648.0)) - 1.0
    }
}

/// True zero-allocation Schroeder Stereo Stone Sanctuary Reverb:
/// - 20ms stereo pre-delay + 4 parallel low-pass-damped comb filters per channel + 2 series allpass diffusers per channel.
/// - Eliminates metallic 2-tap comb ringing and produces a lush, subterranean mossy stone chamber ambience.
private final class TempleCavernReverbBuffer: @unchecked Sendable {
    static let preCapacity: Int = 2048
    static let preMask: Int = 2047
    static let preDelaySamples: Int = 920

    static let combCapacity: Int = 4096
    static let combMask: Int = 4095
    static let apCapacity: Int = 1024
    static let apMask: Int = 1023

    // Mutually prime comb & allpass tap lengths with natural stereo spread
    static let cL0 = 1559, cL1 = 1823, cL2 = 2137, cL3 = 2477
    static let cR0 = 1607, cR1 = 1879, cR2 = 2203, cR3 = 2543
    static let aL0 = 241,  aL1 = 557
    static let aR0 = 263,  aR1 = 593

    let preBufL: UnsafeMutablePointer<Float>
    let preBufR: UnsafeMutablePointer<Float>
    let combBuf: UnsafeMutablePointer<Float> // 8 * 4096 contiguous block (L0..L3, R0..R3)
    let apBuf: UnsafeMutablePointer<Float>   // 4 * 1024 contiguous block (L0..L1, R0..R1)

    var preIdx: Int = 0
    var combIdx: Int = 0
    var apIdx: Int = 0

    var lpfL0: Double = 0, lpfL1: Double = 0, lpfL2: Double = 0, lpfL3: Double = 0
    var lpfR0: Double = 0, lpfR1: Double = 0, lpfR2: Double = 0, lpfR3: Double = 0

    init() {
        preBufL = .allocate(capacity: Self.preCapacity)
        preBufR = .allocate(capacity: Self.preCapacity)
        combBuf = .allocate(capacity: Self.combCapacity * 8)
        apBuf = .allocate(capacity: Self.apCapacity * 4)

        preBufL.initialize(repeating: 0, count: Self.preCapacity)
        preBufR.initialize(repeating: 0, count: Self.preCapacity)
        combBuf.initialize(repeating: 0, count: Self.combCapacity * 8)
        apBuf.initialize(repeating: 0, count: Self.apCapacity * 4)
    }

    deinit {
        preBufL.deallocate()
        preBufR.deallocate()
        combBuf.deallocate()
        apBuf.deallocate()
    }

    func clear() {
        preBufL.update(repeating: 0, count: Self.preCapacity)
        preBufR.update(repeating: 0, count: Self.preCapacity)
        combBuf.update(repeating: 0, count: Self.combCapacity * 8)
        apBuf.update(repeating: 0, count: Self.apCapacity * 4)
        preIdx = 0
        combIdx = 0
        apIdx = 0
        lpfL0 = 0; lpfL1 = 0; lpfL2 = 0; lpfL3 = 0
        lpfR0 = 0; lpfR1 = 0; lpfR2 = 0; lpfR3 = 0
    }

    @inline(__always)
    private func stepComb(lane: Int, delay: Int, input: Double, lpf: inout Double) -> Double {
        let base = lane * Self.combCapacity
        let rIdx = (combIdx - delay) & Self.combMask
        let delayed = Double(combBuf[base + rIdx])
        // Warm mossy-stone HF absorption (~2.5kHz rolloff)
        lpf += 0.33 * (delayed - lpf)
        let fb = input + lpf * 0.70
        combBuf[base + combIdx] = Float(max(-1.8, min(1.8, fb)))
        return lpf
    }

    @inline(__always)
    private func stepAllpass(lane: Int, delay: Int, input: Double) -> Double {
        let base = lane * Self.apCapacity
        let rIdx = (apIdx - delay) & Self.apMask
        let bufOut = Double(apBuf[base + rIdx])
        let g = 0.50
        let v = input + g * bufOut
        apBuf[base + apIdx] = Float(max(-1.8, min(1.8, v)))
        return bufOut - g * v
    }

    @inline(__always)
    func process(sendL: Double, sendR: Double) -> (Double, Double) {
        let preRead = (preIdx - Self.preDelaySamples) & Self.preMask
        let inL = Double(preBufL[preRead]) + sendR * 0.14
        let inR = Double(preBufR[preRead]) + sendL * 0.14
        preBufL[preIdx] = Float(max(-1.5, min(1.5, sendL)))
        preBufR[preIdx] = Float(max(-1.5, min(1.5, sendR)))
        preIdx = (preIdx + 1) & Self.preMask

        let sumL = (
            stepComb(lane: 0, delay: Self.cL0, input: inL, lpf: &lpfL0) +
            stepComb(lane: 1, delay: Self.cL1, input: inL, lpf: &lpfL1) +
            stepComb(lane: 2, delay: Self.cL2, input: inL, lpf: &lpfL2) +
            stepComb(lane: 3, delay: Self.cL3, input: inL, lpf: &lpfL3)
        ) * 0.25

        let sumR = (
            stepComb(lane: 4, delay: Self.cR0, input: inR, lpf: &lpfR0) +
            stepComb(lane: 5, delay: Self.cR1, input: inR, lpf: &lpfR1) +
            stepComb(lane: 6, delay: Self.cR2, input: inR, lpf: &lpfR2) +
            stepComb(lane: 7, delay: Self.cR3, input: inR, lpf: &lpfR3)
        ) * 0.25

        combIdx = (combIdx + 1) & Self.combMask

        let diffL = stepAllpass(lane: 1, delay: Self.aL1, input: stepAllpass(lane: 0, delay: Self.aL0, input: sumL))
        let diffR = stepAllpass(lane: 3, delay: Self.aR1, input: stepAllpass(lane: 2, delay: Self.aR0, input: sumR))
        apIdx = (apIdx + 1) & Self.apMask

        return (diffL, diffR)
    }
}

// MARK: - Zero-Allocation Physical-Modeling BGM Instruments

/// Concert Rosewood Marimba & Gourd Kalimba with mallet strike micro-pitch settle & warm resonator tube body.
private struct MarimbaBarVoice: Sendable {
    var active: Bool = false
    var isKalimba: Bool = false
    var age: Double = 0.0
    var maxDuration: Double = 0.72
    var p1: Double = 0.0
    var p2: Double = 0.0
    var p3: Double = 0.0
    var inc1: Double = 0.0
    var inc2: Double = 0.0
    var inc3: Double = 0.0
    var woodLP: Double = 0.0
    var gainL: Double = 0.0
    var gainR: Double = 0.0

    @inline(__always)
    mutating func noteOn(freq: Double, velocity: Double, pan: Double, isKalimba: Bool, invSR: Double) {
        self.active = true
        self.isKalimba = isKalimba
        self.age = 0.0
        self.maxDuration = isKalimba ? 0.56 : 0.74
        self.p1 = 0.0
        self.p2 = 0.0
        self.p3 = 0.0
        self.woodLP = 0.0
        self.inc1 = freq * invSR
        if isKalimba {
            // Warm Gourd Kalimba: fundamental + hollow octave (2.0x) + delicate soft tine chime (5.82x)
            self.inc2 = freq * 2.00 * invSR
            self.inc3 = freq * 5.82 * invSR
        } else {
            // Concert Rosewood Marimba: fundamental + gourd tube octave (2.0x) + arch-carved bar 2nd mode (3.99x)
            self.inc2 = freq * 2.00 * invSR
            self.inc3 = freq * 3.99 * invSR
        }
        let clampedPan = max(-0.85, min(0.85, pan))
        self.gainL = velocity * Foundation.sqrt(0.5 * (1.0 - clampedPan))
        self.gainR = velocity * Foundation.sqrt(0.5 * (1.0 + clampedPan))
    }

    @inline(__always)
    mutating func step(dt: Double, rng: inout FastXorShift32) -> (Double, Double) {
        guard active else { return (0.0, 0.0) }
        let t = age
        if t >= maxDuration {
            active = false
            return (0.0, 0.0)
        }
        age = t + dt

        // Subtle mallet bar deflection micro-pitch settle (+0.6% over first 5ms) for authentic wooden strike
        let bend = 1.0 + 0.006 * Foundation.exp(-t * 210.0)
        p1 += inc1 * bend
        if p1 >= 1.0 { p1 -= Double(Int(p1)) }
        p2 += inc2 * bend
        if p2 >= 1.0 { p2 -= Double(Int(p2)) }
        p3 += inc3 * bend
        if p3 >= 1.0 { p3 -= Double(Int(p3)) }

        let attack = min(1.0, t * 420.0)
        let tailFade = min(1.0, (maxDuration - t) * 40.0)
        let sample: Double

        if isKalimba {
            let e1 = Foundation.exp(-t * 6.4)
            let e2 = Foundation.exp(-t * 13.5)
            let e3 = Foundation.exp(-t * 42.0)
            let thumbPluck = Foundation.exp(-t * 240.0) * 0.10 * Foundation.sin(TempleScoreTables.twoPi * (p2 * 1.5))
            sample = (Foundation.sin(TempleScoreTables.twoPi * p1) * e1
                + 0.22 * Foundation.sin(TempleScoreTables.twoPi * p2) * e2
                + 0.085 * Foundation.sin(TempleScoreTables.twoPi * p3) * e3
                + thumbPluck) * attack * tailFade
        } else {
            let e1 = Foundation.exp(-t * 7.2)
            let e2 = Foundation.exp(-t * 19.0)
            let e3 = Foundation.exp(-t * 29.5)
            // Soft yarn-wrapped rubber mallet woody transient (low-passed noise burst)
            let rawStrike = rng.nextBipolar() * Foundation.exp(-t * 195.0)
            woodLP += 0.18 * (rawStrike - woodLP)
            sample = (Foundation.sin(TempleScoreTables.twoPi * p1) * e1
                + 0.13 * Foundation.sin(TempleScoreTables.twoPi * p2) * e2
                + 0.28 * Foundation.sin(TempleScoreTables.twoPi * p3) * e3
                + woodLP * 0.22) * attack * tailFade
        }
        return (sample * gainL, sample * gainR)
    }
}

private struct MarimbaVoiceBank: Sendable {
    var v0 = MarimbaBarVoice()
    var v1 = MarimbaBarVoice()
    var v2 = MarimbaBarVoice()
    var v3 = MarimbaBarVoice()
    var v4 = MarimbaBarVoice()
    var v5 = MarimbaBarVoice()
    var v6 = MarimbaBarVoice()
    var v7 = MarimbaBarVoice()

    mutating func reset() {
        v0.active = false; v1.active = false; v2.active = false; v3.active = false
        v4.active = false; v5.active = false; v6.active = false; v7.active = false
    }

    mutating func trigger(freq: Double, velocity: Double, pan: Double, isKalimba: Bool, invSR: Double) {
        if !v0.active { v0.noteOn(freq: freq, velocity: velocity, pan: pan, isKalimba: isKalimba, invSR: invSR); return }
        if !v1.active { v1.noteOn(freq: freq, velocity: velocity, pan: pan, isKalimba: isKalimba, invSR: invSR); return }
        if !v2.active { v2.noteOn(freq: freq, velocity: velocity, pan: pan, isKalimba: isKalimba, invSR: invSR); return }
        if !v3.active { v3.noteOn(freq: freq, velocity: velocity, pan: pan, isKalimba: isKalimba, invSR: invSR); return }
        if !v4.active { v4.noteOn(freq: freq, velocity: velocity, pan: pan, isKalimba: isKalimba, invSR: invSR); return }
        if !v5.active { v5.noteOn(freq: freq, velocity: velocity, pan: pan, isKalimba: isKalimba, invSR: invSR); return }
        if !v6.active { v6.noteOn(freq: freq, velocity: velocity, pan: pan, isKalimba: isKalimba, invSR: invSR); return }
        if !v7.active { v7.noteOn(freq: freq, velocity: velocity, pan: pan, isKalimba: isKalimba, invSR: invSR); return }

        var oldestIdx = 0
        var maxAge = v0.age
        if v1.age > maxAge { maxAge = v1.age; oldestIdx = 1 }
        if v2.age > maxAge { maxAge = v2.age; oldestIdx = 2 }
        if v3.age > maxAge { maxAge = v3.age; oldestIdx = 3 }
        if v4.age > maxAge { maxAge = v4.age; oldestIdx = 4 }
        if v5.age > maxAge { maxAge = v5.age; oldestIdx = 5 }
        if v6.age > maxAge { maxAge = v6.age; oldestIdx = 6 }
        if v7.age > maxAge { oldestIdx = 7 }

        switch oldestIdx {
        case 0: v0.noteOn(freq: freq, velocity: velocity, pan: pan, isKalimba: isKalimba, invSR: invSR)
        case 1: v1.noteOn(freq: freq, velocity: velocity, pan: pan, isKalimba: isKalimba, invSR: invSR)
        case 2: v2.noteOn(freq: freq, velocity: velocity, pan: pan, isKalimba: isKalimba, invSR: invSR)
        case 3: v3.noteOn(freq: freq, velocity: velocity, pan: pan, isKalimba: isKalimba, invSR: invSR)
        case 4: v4.noteOn(freq: freq, velocity: velocity, pan: pan, isKalimba: isKalimba, invSR: invSR)
        case 5: v5.noteOn(freq: freq, velocity: velocity, pan: pan, isKalimba: isKalimba, invSR: invSR)
        case 6: v6.noteOn(freq: freq, velocity: velocity, pan: pan, isKalimba: isKalimba, invSR: invSR)
        default: v7.noteOn(freq: freq, velocity: velocity, pan: pan, isKalimba: isKalimba, invSR: invSR)
        }
    }

    @inline(__always)
    mutating func stepAll(dt: Double, rng: inout FastXorShift32) -> (Double, Double) {
        let a = v0.step(dt: dt, rng: &rng)
        let b = v1.step(dt: dt, rng: &rng)
        let c = v2.step(dt: dt, rng: &rng)
        let d = v3.step(dt: dt, rng: &rng)
        let e = v4.step(dt: dt, rng: &rng)
        let f = v5.step(dt: dt, rng: &rng)
        let g = v6.step(dt: dt, rng: &rng)
        let h = v7.step(dt: dt, rng: &rng)
        return (
            a.0 + b.0 + c.0 + d.0 + e.0 + f.0 + g.0 + h.0,
            a.1 + b.1 + c.1 + d.1 + e.1 + f.1 + g.1 + h.1
        )
    }
}

/// Deep Plucked Contrabass / Bass Marimba voice with smooth finger-damping release.
private struct TemplePluckedBassVoice: Sendable {
    var active: Bool = false
    var damping: Bool = false
    var dampGain: Double = 1.0
    var age: Double = 0.0
    var maxDuration: Double = 0.54
    var p1: Double = 0.0
    var p2: Double = 0.0
    var p3: Double = 0.0
    var inc1: Double = 0.0
    var lpfState: Double = 0.0
    var velocity: Double = 0.0

    mutating func reset() {
        active = false
        damping = false
        dampGain = 1.0
        lpfState = 0.0
    }

    @inline(__always)
    mutating func beginFingerDamp() {
        if active {
            damping = true
        }
    }

    @inline(__always)
    mutating func noteOn(freq: Double, velocity: Double, duration: Double, invSR: Double) {
        self.active = true
        self.damping = false
        self.dampGain = 1.0
        self.age = 0.0
        self.maxDuration = duration
        self.p1 = 0.0
        self.p2 = 0.0
        self.p3 = 0.0
        self.lpfState = 0.0
        self.inc1 = freq * invSR
        self.velocity = velocity
    }

    @inline(__always)
    mutating func step(dt: Double) -> (Double, Double) {
        guard active else { return (0.0, 0.0) }
        let t = age
        if t >= maxDuration {
            active = false
            return (0.0, 0.0)
        }
        age = t + dt

        if damping {
            dampGain *= Foundation.exp(-dt * 120.0)
            if dampGain < 1e-4 {
                active = false
                return (0.0, 0.0)
            }
        }

        p1 += inc1
        if p1 >= 1.0 { p1 -= Double(Int(p1)) }
        p2 += inc1 * 2.0
        if p2 >= 1.0 { p2 -= Double(Int(p2)) }
        p3 += inc1 * 3.0
        if p3 >= 1.0 { p3 -= Double(Int(p3)) }

        let attack = min(1.0, t * 310.0)
        let release = min(1.0, (maxDuration - t) * 36.0)
        let bodyEnv = Foundation.exp(-t * 5.2) * attack * release * dampGain
        let pluckEnv = Foundation.exp(-t * 22.0)

        let raw = Foundation.sin(TempleScoreTables.twoPi * p1)
            + (0.34 + 0.28 * pluckEnv) * Foundation.sin(TempleScoreTables.twoPi * p2)
            + (0.14 * pluckEnv) * Foundation.sin(TempleScoreTables.twoPi * p3)

        // Dynamic pluck low-pass filter (opens warmly on attack, settles into deep woody fundamental)
        let alpha = min(0.45, 0.045 + 0.16 * pluckEnv)
        lpfState += alpha * (raw - lpfState)

        let out = lpfState * bodyEnv * velocity
        return (out * 0.72, out * 0.72)
    }
}

/// Click-free 2-voice alternating contrabass bank (damps ringing string smoothly over ~20ms when next note plucks).
private struct TemplePluckedBassBank: Sendable {
    var b0 = TemplePluckedBassVoice()
    var b1 = TemplePluckedBassVoice()
    var useSecondVoice: Bool = false

    mutating func reset() {
        b0.reset()
        b1.reset()
        useSecondVoice = false
    }

    @inline(__always)
    mutating func noteOn(freq: Double, velocity: Double, duration: Double, invSR: Double) {
        if useSecondVoice {
            b0.beginFingerDamp()
            b1.noteOn(freq: freq, velocity: velocity, duration: duration, invSR: invSR)
        } else {
            b1.beginFingerDamp()
            b0.noteOn(freq: freq, velocity: velocity, duration: duration, invSR: invSR)
        }
        useSecondVoice.toggle()
    }

    @inline(__always)
    mutating func step(dt: Double) -> (Double, Double) {
        let a = b0.step(dt: dt)
        let b = b1.step(dt: dt)
        return (a.0 + b.0, a.1 + b.1)
    }
}

/// Expressive Solo Bamboo Shakuhachi / Temple Panpipe with phrased breathing, legato glide, and delayed vibrato.
private struct SoloTempleFluteVoice: Sendable {
    var gateRemaining: Double = 0.0
    var noteAge: Double = 0.0
    var env: Double = 0.0
    var targetHz: Double = 587.33
    var currentHz: Double = 587.33
    var p1: Double = 0.0
    var p2: Double = 0.0
    var p3: Double = 0.0
    var vibPhase: Double = 0.0
    var chiffLP: Double = 0.0
    var chiffBP: Double = 0.0
    var boreLP: Double = 0.0
    var noteVelocity: Double = 0.20

    mutating func reset() {
        gateRemaining = 0.0
        noteAge = 0.0
        env = 0.0
        chiffLP = 0.0
        chiffBP = 0.0
        boreLP = 0.0
    }

    @inline(__always)
    mutating func noteOn(freq: Double, durationSeconds: Double, velocity: Double) {
        let wasSinging = env > 0.08
        targetHz = freq
        if !wasSinging {
            currentHz = freq * 0.992 // Subtle upward breath scoop on fresh phrase start
            noteAge = 0.0
        } else {
            // Legato articulation: slight dip in noteAge for gentle breath pulse without breaking phrase
            noteAge = min(noteAge, 0.10)
        }
        gateRemaining = durationSeconds
        noteVelocity = velocity
    }

    @inline(__always)
    mutating func step(dt: Double, rng: inout FastXorShift32) -> (Double, Double) {
        if gateRemaining > 0.0 {
            gateRemaining -= dt
            // Smooth 75ms bamboo breath swell
            env += (1.0 - env) * min(1.0, dt * 15.0)
        } else {
            // Natural 140ms breath release into temple air
            env *= Foundation.exp(-dt * 11.5)
        }

        guard env > 1e-4 else { return (0.0, 0.0) }
        noteAge += dt

        // Expressive legato portamento
        currentHz += (targetHz - currentHz) * min(1.0, dt * 26.0)

        // Delayed human vibrato (blooms smoothly after 160ms of sustained breath)
        vibPhase += 5.25 * dt
        if vibPhase >= 1.0 { vibPhase -= 1.0 }
        let vibRamp = min(1.0, max(0.0, (noteAge - 0.15) * 3.5))
        let instHz = currentHz * (1.0 + 0.0046 * vibRamp * Foundation.sin(TempleScoreTables.twoPi * vibPhase))

        let inc = instHz * dt
        p1 += inc
        if p1 >= 1.0 { p1 -= Double(Int(p1)) }
        p2 += inc * 2.0
        if p2 >= 1.0 { p2 -= Double(Int(p2)) }
        p3 += inc * 3.0
        if p3 >= 1.0 { p3 -= Double(Int(p3)) }

        // Bamboo embouchure air-jet chiff (strongest on initial 85ms attack, airy whisper during sustain)
        let chiffBurst = Foundation.exp(-noteAge * 16.0)
        let rawNoise = rng.nextBipolar()
        let fCut = min(0.36, max(0.02, 2.0 * Foundation.sin(Double.pi * min(3400.0, instHz * 2.2) * dt)))
        chiffLP += fCut * chiffBP
        let high = rawNoise - chiffLP - 0.58 * chiffBP
        chiffBP += fCut * high
        let chiff = chiffBP * (0.045 + 0.14 * chiffBurst)

        let rawPipe = Foundation.sin(TempleScoreTables.twoPi * p1)
            + 0.14 * Foundation.sin(TempleScoreTables.twoPi * p2)
            + 0.11 * Foundation.sin(TempleScoreTables.twoPi * p3)
            + chiff

        // Warm wooden bore low-pass (~2.1 kHz) so flute is silky and breathy, never harsh
        boreLP += 0.24 * (rawPipe - boreLP)
        let shaped = boreLP * env * noteVelocity

        // Subtle stereo placement slightly right-of-center with gentle vibrato width
        return (shaped * 0.66, shaped * 0.78)
    }
}

/// Subdued, warm chorus-detuned Sanctuary Choir/String Fifth Aura (ultra-low-passed, slow natural breathing).
private struct SanctuaryWarmPad: Sendable {
    var targetRootHz: Double = 146.83
    var targetFifthHz: Double = 220.00
    var curRootHz: Double = 146.83
    var curFifthHz: Double = 220.00

    var pRootA: Double = 0.0
    var pRootB: Double = 0.25
    var pFifth: Double = 0.50
    var breathLFO: Double = 0.0
    var lpfL: Double = 0.0
    var lpfR: Double = 0.0
    var smoothGain: Double = 0.0

    mutating func reset() {
        smoothGain = 0.0
        lpfL = 0.0
        lpfR = 0.0
    }

    mutating func setHarmony(rootMIDI: UInt8, fifthMIDI: UInt8) {
        targetRootHz = TempleScoreTables.midiHz[Int(rootMIDI & 0x7F)]
        targetFifthHz = TempleScoreTables.midiHz[Int(fifthMIDI & 0x7F)]
    }

    @inline(__always)
    mutating func step(dt: Double, targetGain: Double) -> (Double, Double) {
        let slew = min(1.0, dt * 8.0)
        curRootHz += (targetRootHz - curRootHz) * slew
        curFifthHz += (targetFifthHz - curFifthHz) * slew
        smoothGain += (targetGain - smoothGain) * min(1.0, dt * 5.0)

        guard smoothGain > 1e-5 else { return (0.0, 0.0) }

        breathLFO += 0.23 * dt
        if breathLFO >= 1.0 { breathLFO -= 1.0 }
        let swell = 0.78 + 0.22 * Foundation.sin(TempleScoreTables.twoPi * breathLFO)

        // Warm ±3.5 cent stereo ensemble detune on soft triangle-like harmonic blend
        pRootA += (curRootHz * 0.9980) * dt
        if pRootA >= 1.0 { pRootA -= Double(Int(pRootA)) }
        pRootB += (curRootHz * 1.0020) * dt
        if pRootB >= 1.0 { pRootB -= Double(Int(pRootB)) }
        pFifth += curFifthHz * dt
        if pFifth >= 1.0 { pFifth -= Double(Int(pFifth)) }

        let sigL = Foundation.sin(TempleScoreTables.twoPi * pRootA)
            + 0.42 * Foundation.sin(TempleScoreTables.twoPi * pFifth)
        let sigR = Foundation.sin(TempleScoreTables.twoPi * pRootB)
            + 0.42 * Foundation.sin(TempleScoreTables.twoPi * pFifth)

        lpfL += 0.08 * (sigL - lpfL)
        lpfR += 0.08 * (sigR - lpfR)

        let g = smoothGain * swell
        return (lpfL * g, lpfR * g)
    }
}

/// Tribal Percussion Ensemble: Udu water-clay pot, Djembe open skin, hollow Bamboo Woodblock & Seed Shaker.
private struct HandDrumVoice: Sendable {
    var active: Bool = false
    var kind: UInt8 = 0
    var age: Double = 0.0
    var maxDuration: Double = 0.36
    var phase1: Double = 0.0
    var phase2: Double = 0.0
    var bpLow: Double = 0.0
    var bpBand: Double = 0.0
    var gainL: Double = 0.0
    var gainR: Double = 0.0

    @inline(__always)
    mutating func trigger(kind: UInt8, velocity: Double) {
        self.active = true
        self.kind = kind
        self.age = 0.0
        self.phase1 = 0.0
        self.phase2 = 0.0
        self.bpLow = 0.0
        self.bpBand = 0.0

        let pan: Double
        switch kind {
        case 1: // Deep Udu clay pot bass (center)
            self.maxDuration = 0.36
            pan = 0.0
        case 2: // Warm Djembe open skin (slightly left)
            self.maxDuration = 0.25
            pan = -0.24
        case 3: // Hollow Bamboo Woodblock / Rim knock (slightly right)
            self.maxDuration = 0.14
            pan = 0.26
        default: // Organic seed-pod shaker
            self.maxDuration = 0.10
            pan = -0.16
        }
        self.gainL = velocity * Foundation.sqrt(0.5 * (1.0 - pan))
        self.gainR = velocity * Foundation.sqrt(0.5 * (1.0 + pan))
    }

    @inline(__always)
    mutating func step(dt: Double, rng: inout FastXorShift32) -> (Double, Double) {
        guard active else { return (0.0, 0.0) }
        let t = age
        if t >= maxDuration {
            active = false
            return (0.0, 0.0)
        }
        age = t + dt

        let attack = min(1.0, t * 520.0)
        let sig: Double
        switch kind {
        case 1:
            // Authentic Udu clay-vessel water-air pitch bend: 122Hz -> 60Hz dip -> subtle 70Hz cavity bloom
            let strikeDrop = 62.0 * Foundation.exp(-t * 48.0)
            let airBloom = 10.0 * Foundation.sin(min(Double.pi, t * 18.0)) * Foundation.exp(-t * 8.0)
            let freq = 60.0 + strikeDrop + airBloom
            phase1 += freq * dt
            if phase1 >= 1.0 { phase1 -= Double(Int(phase1)) }
            sig = Foundation.sin(TempleScoreTables.twoPi * phase1) * Foundation.exp(-t * 9.8) * attack

        case 2:
            // Djembe warm woody membrane (224 Hz -> 164 Hz + 1.57x drumhead ring)
            let freq = 164.0 + 60.0 * Foundation.exp(-t * 44.0)
            phase1 += freq * dt
            if phase1 >= 1.0 { phase1 -= Double(Int(phase1)) }
            phase2 += (freq * 1.57) * dt
            if phase2 >= 1.0 { phase2 -= Double(Int(phase2)) }
            let body = Foundation.sin(TempleScoreTables.twoPi * phase1)
                + 0.28 * Foundation.sin(TempleScoreTables.twoPi * phase2) * Foundation.exp(-t * 28.0)
            sig = body * Foundation.exp(-t * 17.0) * attack

        case 3:
            // Hollow Temple Bamboo Woodblock (clean resonant wood pitch + subtle click, zero harsh white-noise)
            let freq = 395.0 + 115.0 * Foundation.exp(-t * 85.0)
            phase1 += freq * dt
            if phase1 >= 1.0 { phase1 -= Double(Int(phase1)) }
            phase2 += (freq * 2.38) * dt
            if phase2 >= 1.0 { phase2 -= Double(Int(phase2)) }
            sig = (Foundation.sin(TempleScoreTables.twoPi * phase1)
                + 0.32 * Foundation.sin(TempleScoreTables.twoPi * phase2) * Foundation.exp(-t * 55.0))
                * Foundation.exp(-t * 34.0) * attack

        default:
            // Silky bamboo seed-pod shaker
            let rawN = rng.nextBipolar()
            bpLow += 0.32 * bpBand
            let high = rawN - bpLow - 0.52 * bpBand
            bpBand += 0.32 * high
            sig = bpBand * Foundation.exp(-t * 50.0) * attack
        }

        return (sig * gainL, sig * gainR)
    }
}

private struct HandDrumVoiceBank: Sendable {
    var d0 = HandDrumVoice()
    var d1 = HandDrumVoice()
    var d2 = HandDrumVoice()
    var d3 = HandDrumVoice()

    mutating func reset() {
        d0.active = false; d1.active = false; d2.active = false; d3.active = false
    }

    mutating func trigger(kind: UInt8, velocity: Double) {
        switch kind {
        case 1: d0.trigger(kind: kind, velocity: velocity)
        case 2: d1.trigger(kind: kind, velocity: velocity)
        case 3: d2.trigger(kind: kind, velocity: velocity)
        default: d3.trigger(kind: kind, velocity: velocity)
        }
    }

    @inline(__always)
    mutating func stepAll(dt: Double, rng: inout FastXorShift32) -> (Double, Double) {
        let a = d0.step(dt: dt, rng: &rng)
        let b = d1.step(dt: dt, rng: &rng)
        let c = d2.step(dt: dt, rng: &rng)
        let d = d3.step(dt: dt, rng: &rng)
        return (a.0 + b.0 + c.0 + d.0, a.1 + b.1 + c.1 + d.1)
    }
}

// MARK: - Zero-Allocation Polyphonic Procedural SFX Voices (All 14 TempleAudioCue Events)

private struct ProceduralSFXVoice: Sendable {
    var active: Bool = false
    var cueTag: UInt8 = 0
    var delaySamples: Int = 0
    var totalSamples: Int = 1
    var ageSamples: Int = 0

    var fStart: Double = 440.0
    var fEnd: Double = 440.0
    var sweepRate: Double = 0.0
    var amp: Double = 0.3
    var decayRate: Double = 8.0

    var ratio2: Double = 2.0
    var amp2: Double = 0.0
    var ratio3: Double = 3.0
    var amp3: Double = 0.0

    var noiseAmp: Double = 0.0
    var bpFreq: Double = 1000.0
    var bpQ: Double = 2.0

    var vibHz: Double = 0.0
    var vibDepth: Double = 0.0
    var gainL: Double = 0.2
    var gainR: Double = 0.2

    var p1: Double = 0.0
    var p2: Double = 0.0
    var p3: Double = 0.0
    var bpLow: Double = 0.0
    var bpBand: Double = 0.0

    @inline(__always)
    mutating func configure(
        cueTag: UInt8,
        delaySeconds: Double,
        durationSeconds: Double,
        fStart: Double,
        fEnd: Double,
        sweepRate: Double,
        amp: Double,
        decayRate: Double,
        ratio2: Double = 2.0,
        amp2: Double = 0.0,
        ratio3: Double = 3.0,
        amp3: Double = 0.0,
        noiseAmp: Double = 0.0,
        bpFreq: Double = 1000.0,
        bpQ: Double = 2.0,
        vibHz: Double = 0.0,
        vibDepth: Double = 0.0,
        pan: Double = 0.0,
        sampleRate: Double
    ) {
        self.active = true
        self.cueTag = cueTag
        self.delaySamples = max(0, Int(delaySeconds * sampleRate))
        self.totalSamples = max(1, Int(durationSeconds * sampleRate))
        self.ageSamples = 0
        self.fStart = fStart
        self.fEnd = fEnd
        self.sweepRate = sweepRate
        self.amp = amp
        self.decayRate = decayRate
        self.ratio2 = ratio2
        self.amp2 = amp2
        self.ratio3 = ratio3
        self.amp3 = amp3
        self.noiseAmp = noiseAmp
        self.bpFreq = bpFreq
        self.bpQ = bpQ
        self.vibHz = vibHz
        self.vibDepth = vibDepth
        let clampedPan = max(-0.9, min(0.9, pan))
        self.gainL = amp * Foundation.sqrt(0.5 * (1.0 - clampedPan))
        self.gainR = amp * Foundation.sqrt(0.5 * (1.0 + clampedPan))
        self.p1 = 0.0
        self.p2 = 0.0
        self.p3 = 0.0
        self.bpLow = 0.0
        self.bpBand = 0.0
    }

    @inline(__always)
    mutating func step(invSR: Double, rng: inout FastXorShift32) -> (Double, Double) {
        guard active else { return (0.0, 0.0) }
        if delaySamples > 0 {
            delaySamples -= 1
            return (0.0, 0.0)
        }
        if ageSamples >= totalSamples {
            active = false
            return (0.0, 0.0)
        }

        let t = Double(ageSamples) * invSR
        let remaining = Double(totalSamples - ageSamples) * invSR
        ageSamples += 1

        let attack = min(1.0, t * 440.0)
        let release = min(1.0, remaining * 90.0)
        let env = attack * release * Foundation.exp(-t * decayRate)

        var freq: Double
        if sweepRate > 0.0 {
            let alpha = 1.0 - Foundation.exp(-t * sweepRate)
            freq = fStart + (fEnd - fStart) * alpha
        } else {
            let progress = min(1.0, t / max(0.001, Double(totalSamples) * invSR))
            freq = fStart + (fEnd - fStart) * progress
        }

        if vibDepth > 0.0 {
            freq *= (1.0 + vibDepth * Foundation.sin(TempleScoreTables.twoPi * vibHz * t))
        }

        p1 += freq * invSR
        if p1 >= 1.0 { p1 -= Double(Int(p1)) }
        var sig = Foundation.sin(TempleScoreTables.twoPi * p1)

        if amp2 > 0.0 {
            p2 += (freq * ratio2) * invSR
            if p2 >= 1.0 { p2 -= Double(Int(p2)) }
            sig += amp2 * Foundation.sin(TempleScoreTables.twoPi * p2) * Foundation.exp(-t * decayRate * 1.45)
        }

        if amp3 > 0.0 {
            p3 += (freq * ratio3) * invSR
            if p3 >= 1.0 { p3 -= Double(Int(p3)) }
            sig += amp3 * Foundation.sin(TempleScoreTables.twoPi * p3) * Foundation.exp(-t * decayRate * 2.10)
        }

        if noiseAmp > 0.0 {
            let rawN = rng.nextBipolar()
            let trackedHz = min(9_500.0, max(60.0, bpFreq * (freq / max(40.0, fStart))))
            let cutoff = min(0.40, max(0.005, 2.0 * Foundation.sin(Double.pi * trackedHz * invSR)))
            let damp = max(0.28, min(1.6, 1.0 / max(0.62, bpQ)))
            bpLow += cutoff * bpBand
            let high = rawN - bpLow - damp * bpBand
            bpBand += cutoff * high
            sig += noiseAmp * bpBand
        }

        let shaped = sig * env
        return (shaped * gainL, shaped * gainR)
    }
}

private struct SFXVoiceBank: Sendable {
    var s0 = ProceduralSFXVoice()
    var s1 = ProceduralSFXVoice()
    var s2 = ProceduralSFXVoice()
    var s3 = ProceduralSFXVoice()
    var s4 = ProceduralSFXVoice()
    var s5 = ProceduralSFXVoice()
    var s6 = ProceduralSFXVoice()
    var s7 = ProceduralSFXVoice()
    var s8 = ProceduralSFXVoice()
    var s9 = ProceduralSFXVoice()
    var s10 = ProceduralSFXVoice()
    var s11 = ProceduralSFXVoice()

    mutating func reset() {
        s0.active = false; s1.active = false; s2.active = false; s3.active = false
        s4.active = false; s5.active = false; s6.active = false; s7.active = false
        s8.active = false; s9.active = false; s10.active = false; s11.active = false
    }

    var hasActiveVoices: Bool {
        s0.active || s1.active || s2.active || s3.active
            || s4.active || s5.active || s6.active || s7.active
            || s8.active || s9.active || s10.active || s11.active
    }

    mutating func allocateAndConfigure(_ configureBlock: (inout ProceduralSFXVoice) -> Void, replaceCueTag: UInt8 = 0) {
        if replaceCueTag != 0 {
            if s0.active && s0.cueTag == replaceCueTag { configureBlock(&s0); return }
            if s1.active && s1.cueTag == replaceCueTag { configureBlock(&s1); return }
            if s2.active && s2.cueTag == replaceCueTag { configureBlock(&s2); return }
            if s3.active && s3.cueTag == replaceCueTag { configureBlock(&s3); return }
            if s4.active && s4.cueTag == replaceCueTag { configureBlock(&s4); return }
            if s5.active && s5.cueTag == replaceCueTag { configureBlock(&s5); return }
        }

        if !s0.active { configureBlock(&s0); return }
        if !s1.active { configureBlock(&s1); return }
        if !s2.active { configureBlock(&s2); return }
        if !s3.active { configureBlock(&s3); return }
        if !s4.active { configureBlock(&s4); return }
        if !s5.active { configureBlock(&s5); return }
        if !s6.active { configureBlock(&s6); return }
        if !s7.active { configureBlock(&s7); return }
        if !s8.active { configureBlock(&s8); return }
        if !s9.active { configureBlock(&s9); return }
        if !s10.active { configureBlock(&s10); return }
        if !s11.active { configureBlock(&s11); return }

        var bestIdx = 0
        var bestAge = s0.ageSamples
        if s1.ageSamples > bestAge { bestAge = s1.ageSamples; bestIdx = 1 }
        if s2.ageSamples > bestAge { bestAge = s2.ageSamples; bestIdx = 2 }
        if s3.ageSamples > bestAge { bestAge = s3.ageSamples; bestIdx = 3 }
        if s4.ageSamples > bestAge { bestAge = s4.ageSamples; bestIdx = 4 }
        if s5.ageSamples > bestAge { bestAge = s5.ageSamples; bestIdx = 5 }
        if s6.ageSamples > bestAge { bestAge = s6.ageSamples; bestIdx = 6 }
        if s7.ageSamples > bestAge { bestAge = s7.ageSamples; bestIdx = 7 }
        if s8.ageSamples > bestAge { bestAge = s8.ageSamples; bestIdx = 8 }
        if s9.ageSamples > bestAge { bestAge = s9.ageSamples; bestIdx = 9 }
        if s10.ageSamples > bestAge { bestAge = s10.ageSamples; bestIdx = 10 }
        if s11.ageSamples > bestAge { bestIdx = 11 }

        switch bestIdx {
        case 0: configureBlock(&s0)
        case 1: configureBlock(&s1)
        case 2: configureBlock(&s2)
        case 3: configureBlock(&s3)
        case 4: configureBlock(&s4)
        case 5: configureBlock(&s5)
        case 6: configureBlock(&s6)
        case 7: configureBlock(&s7)
        case 8: configureBlock(&s8)
        case 9: configureBlock(&s9)
        case 10: configureBlock(&s10)
        default: configureBlock(&s11)
        }
    }

    @inline(__always)
    mutating func stepAll(invSR: Double, rng: inout FastXorShift32) -> (Double, Double) {
        let v0 = s0.step(invSR: invSR, rng: &rng)
        let v1 = s1.step(invSR: invSR, rng: &rng)
        let v2 = s2.step(invSR: invSR, rng: &rng)
        let v3 = s3.step(invSR: invSR, rng: &rng)
        let v4 = s4.step(invSR: invSR, rng: &rng)
        let v5 = s5.step(invSR: invSR, rng: &rng)
        let v6 = s6.step(invSR: invSR, rng: &rng)
        let v7 = s7.step(invSR: invSR, rng: &rng)
        let v8 = s8.step(invSR: invSR, rng: &rng)
        let v9 = s9.step(invSR: invSR, rng: &rng)
        let v10 = s10.step(invSR: invSR, rng: &rng)
        let v11 = s11.step(invSR: invSR, rng: &rng)
        return (
            v0.0 + v1.0 + v2.0 + v3.0 + v4.0 + v5.0 + v6.0 + v7.0 + v8.0 + v9.0 + v10.0 + v11.0,
            v0.1 + v1.1 + v2.1 + v3.1 + v4.1 + v5.1 + v6.1 + v7.1 + v8.1 + v9.1 + v10.1 + v11.1
        )
    }
}

// MARK: - Lock-Protected Real-Time DSP Synthesizer Core

private struct TempleSynthCore: Sendable {
    let sampleRate: Double
    let invSampleRate: Double

    var musicEnabled: Bool = true
    var sfxEnabled: Bool = true
    var masterVolume: Float = 0.88

    var inTempleChamber: Bool = false
    var hasConfiguredMode: Bool = false
    var currentStep: Int = 0
    var samplesUntilNextStep: Int = 0
    var totalSamplesRendered: Int64 = 0

    // Retrigger cooldown timestamps (in rendered samples) for continuous physics cues
    var lastCrateScrapeSample: Int64 = -100_000
    var lastPlatformTickSample: Int64 = -100_000
    var lastDoorOpenSample: Int64 = -100_000

    var rng = FastXorShift32()
    var marimbaBank = MarimbaVoiceBank()
    var bassVoice = TemplePluckedBassBank()
    var soloFlute = SoloTempleFluteVoice()
    var warmPad = SanctuaryWarmPad()
    var drumBank = HandDrumVoiceBank()
    var sfxBank = SFXVoiceBank()
    let reverb = TempleCavernReverbBuffer()

    init(sampleRate: Double) {
        let sr = max(8_000.0, sampleRate)
        self.sampleRate = sr
        self.invSampleRate = 1.0 / sr
    }

    mutating func resetPlayback() {
        currentStep = 0
        samplesUntilNextStep = 0
        marimbaBank.reset()
        bassVoice.reset()
        soloFlute.reset()
        warmPad.reset()
        drumBank.reset()
        sfxBank.reset()
        reverb.clear()
    }

    mutating func setMusicMode(inTempleChamber: Bool) {
        guard !hasConfiguredMode || self.inTempleChamber != inTempleChamber else {
            return
        }
        self.hasConfiguredMode = true
        self.inTempleChamber = inTempleChamber
        self.currentStep = 0
        self.samplesUntilNextStep = 0
        self.soloFlute.reset()
    }

    mutating func triggerCue(_ cue: TempleAudioCue) {
        guard sfxEnabled else { return }
        let sr = sampleRate

        switch cue {
        case .jumpFireboy:
            // Agile warm flame-whoosh + nimble wooden spring (pure D-Dorian consonant pitch contour)
            sfxBank.allocateAndConfigure({ v in
                v.configure(
                    cueTag: 1, delaySeconds: 0.0, durationSeconds: 0.19,
                    fStart: 196.0, fEnd: 415.0, sweepRate: 15.5,
                    amp: 0.42, decayRate: 7.4,
                    ratio2: 2.00, amp2: 0.28, ratio3: 3.00, amp3: 0.09,
                    noiseAmp: 0.22, bpFreq: 860.0, bpQ: 2.4,
                    pan: -0.16, sampleRate: sr
                )
            })

        case .jumpWatergirl:
            // Crisp liquid droplet upward chirp + delicate secondary bubble pop
            sfxBank.allocateAndConfigure({ v in
                v.configure(
                    cueTag: 2, delaySeconds: 0.0, durationSeconds: 0.18,
                    fStart: 280.0, fEnd: 640.0, sweepRate: 17.5,
                    amp: 0.40, decayRate: 8.2,
                    ratio2: 2.00, amp2: 0.24, ratio3: 3.98, amp3: 0.08,
                    noiseAmp: 0.10, bpFreq: 1380.0, bpQ: 3.4,
                    pan: 0.16, sampleRate: sr
                )
            })
            sfxBank.allocateAndConfigure({ v in
                v.configure(
                    cueTag: 2, delaySeconds: 0.032, durationSeconds: 0.12,
                    fStart: 783.99, fEnd: 987.77, sweepRate: 22.0,
                    amp: 0.19, decayRate: 13.0,
                    ratio2: 2.00, amp2: 0.14, ratio3: 1.0, amp3: 0.0,
                    pan: 0.20, sampleRate: sr
                )
            })

        case .pickupFireGem:
            // Radiant ruby harp-bell chime in pure D-Dorian (D5 -> A5 -> D6, zero F# clash!)
            sfxBank.allocateAndConfigure({ v in
                v.configure(
                    cueTag: 3, delaySeconds: 0.000, durationSeconds: 0.32,
                    fStart: 587.33, fEnd: 587.33, sweepRate: 0.0,
                    amp: 0.32, decayRate: 6.4,
                    ratio2: 2.00, amp2: 0.24, ratio3: 3.99, amp3: 0.12,
                    pan: -0.18, sampleRate: sr
                )
            })
            sfxBank.allocateAndConfigure({ v in
                v.configure(
                    cueTag: 3, delaySeconds: 0.034, durationSeconds: 0.34,
                    fStart: 880.00, fEnd: 880.00, sweepRate: 0.0,
                    amp: 0.32, decayRate: 6.0,
                    ratio2: 2.00, amp2: 0.22, ratio3: 3.99, amp3: 0.10,
                    pan: 0.0, sampleRate: sr
                )
            })
            sfxBank.allocateAndConfigure({ v in
                v.configure(
                    cueTag: 3, delaySeconds: 0.068, durationSeconds: 0.38,
                    fStart: 1174.66, fEnd: 1174.66, sweepRate: 0.0,
                    amp: 0.35, decayRate: 5.2,
                    ratio2: 2.00, amp2: 0.20, ratio3: 3.00, amp3: 0.08,
                    vibHz: 5.8, vibDepth: 0.0025, pan: 0.20, sampleRate: sr
                )
            })

        case .pickupWaterGem:
            // Shimmering sapphire crystal chime in pure D-Dorian (F5 -> C6 -> E6)
            sfxBank.allocateAndConfigure({ v in
                v.configure(
                    cueTag: 4, delaySeconds: 0.000, durationSeconds: 0.32,
                    fStart: 698.46, fEnd: 698.46, sweepRate: 0.0,
                    amp: 0.31, decayRate: 6.4,
                    ratio2: 2.00, amp2: 0.24, ratio3: 3.99, amp3: 0.11,
                    pan: 0.18, sampleRate: sr
                )
            })
            sfxBank.allocateAndConfigure({ v in
                v.configure(
                    cueTag: 4, delaySeconds: 0.036, durationSeconds: 0.34,
                    fStart: 1046.50, fEnd: 1046.50, sweepRate: 0.0,
                    amp: 0.31, decayRate: 5.8,
                    ratio2: 2.00, amp2: 0.22, ratio3: 3.00, amp3: 0.09,
                    pan: 0.0, sampleRate: sr
                )
            })
            sfxBank.allocateAndConfigure({ v in
                v.configure(
                    cueTag: 4, delaySeconds: 0.072, durationSeconds: 0.38,
                    fStart: 1318.51, fEnd: 1318.51, sweepRate: 0.0,
                    amp: 0.34, decayRate: 5.0,
                    ratio2: 2.00, amp2: 0.20, ratio3: 3.00, amp3: 0.07,
                    vibHz: 6.2, vibDepth: 0.0025, pan: -0.18, sampleRate: sr
                )
            })

        case .pickupGreenDiamond:
            // Sacred Emerald Relic Sanctuary Cascade (D4 warm root + D5 -> F5 -> A5 -> C6 -> D6)
            sfxBank.allocateAndConfigure({ v in
                v.configure(
                    cueTag: 5, delaySeconds: 0.000, durationSeconds: 0.54,
                    fStart: 293.66, fEnd: 293.66, sweepRate: 0.0,
                    amp: 0.25, decayRate: 3.6,
                    ratio2: 2.00, amp2: 0.24, ratio3: 3.99, amp3: 0.14,
                    pan: 0.0, sampleRate: sr
                )
            })
            spawnEmeraldArpeggioNote(delay: 0.00, freq: 587.33, pan: -0.28, sr: sr)
            spawnEmeraldArpeggioNote(delay: 0.05, freq: 698.46, pan: -0.12, sr: sr)
            spawnEmeraldArpeggioNote(delay: 0.10, freq: 880.00, pan:  0.04, sr: sr)
            spawnEmeraldArpeggioNote(delay: 0.15, freq: 1046.50, pan: 0.18, sr: sr)
            spawnEmeraldArpeggioNote(delay: 0.21, freq: 1174.66, pan: 0.28, sr: sr)

        case .leverToggle:
            // Mechanical ancient wood-and-stone lever clunk + crisp latch lock
            sfxBank.allocateAndConfigure({ v in
                v.configure(
                    cueTag: 6, delaySeconds: 0.000, durationSeconds: 0.17,
                    fStart: 178.0, fEnd: 96.0, sweepRate: 30.0,
                    amp: 0.42, decayRate: 13.5,
                    ratio2: 1.58, amp2: 0.34, ratio3: 2.85, amp3: 0.16,
                    noiseAmp: 0.24, bpFreq: 540.0, bpQ: 2.2,
                    pan: -0.08, sampleRate: sr
                )
            })
            sfxBank.allocateAndConfigure({ v in
                v.configure(
                    cueTag: 6, delaySeconds: 0.036, durationSeconds: 0.22,
                    fStart: 780.0, fEnd: 523.25, sweepRate: 36.0,
                    amp: 0.36, decayRate: 11.5,
                    ratio2: 2.00, amp2: 0.34, ratio3: 3.99, amp3: 0.16,
                    noiseAmp: 0.14, bpFreq: 1650.0, bpQ: 3.4,
                    pan: 0.10, sampleRate: sr
                )
            })

        case .buttonPress:
            // Weighted stone pressure plate sink + warm resonant glyph chime (D5)
            sfxBank.allocateAndConfigure({ v in
                v.configure(
                    cueTag: 7, delaySeconds: 0.000, durationSeconds: 0.21,
                    fStart: 270.0, fEnd: 138.0, sweepRate: 26.0,
                    amp: 0.42, decayRate: 10.8,
                    ratio2: 1.50, amp2: 0.28, ratio3: 3.00, amp3: 0.12,
                    noiseAmp: 0.16, bpFreq: 460.0, bpQ: 2.3,
                    pan: 0.0, sampleRate: sr
                )
            })
            sfxBank.allocateAndConfigure({ v in
                v.configure(
                    cueTag: 7, delaySeconds: 0.018, durationSeconds: 0.25,
                    fStart: 587.33, fEnd: 587.33, sweepRate: 0.0,
                    amp: 0.24, decayRate: 8.5,
                    ratio2: 2.00, amp2: 0.20, ratio3: 3.99, amp3: 0.14,
                    pan: 0.0, sampleRate: sr
                )
            })

        case .buttonRelease:
            sfxBank.allocateAndConfigure({ v in
                v.configure(
                    cueTag: 8, delaySeconds: 0.000, durationSeconds: 0.20,
                    fStart: 148.0, fEnd: 280.0, sweepRate: 24.0,
                    amp: 0.37, decayRate: 11.0,
                    ratio2: 1.50, amp2: 0.26, ratio3: 3.00, amp3: 0.10,
                    noiseAmp: 0.13, bpFreq: 580.0, bpQ: 2.3,
                    pan: 0.0, sampleRate: sr
                )
            })
            sfxBank.allocateAndConfigure({ v in
                v.configure(
                    cueTag: 8, delaySeconds: 0.016, durationSeconds: 0.21,
                    fStart: 440.00, fEnd: 440.00, sweepRate: 0.0,
                    amp: 0.22, decayRate: 9.8,
                    ratio2: 2.00, amp2: 0.18, ratio3: 3.99, amp3: 0.10,
                    pan: 0.0, sampleRate: sr
                )
            })

        case .platformSlideTick:
            let minGap = Int64(sr * 0.088)
            guard totalSamplesRendered - lastPlatformTickSample >= minGap else { return }
            lastPlatformTickSample = totalSamplesRendered
            sfxBank.allocateAndConfigure({ v in
                v.configure(
                    cueTag: 9, delaySeconds: 0.000, durationSeconds: 0.22,
                    fStart: 98.0, fEnd: 82.41, sweepRate: 10.0,
                    amp: 0.38, decayRate: 8.5,
                    ratio2: 1.50, amp2: 0.32, ratio3: 2.98, amp3: 0.14,
                    noiseAmp: 0.22, bpFreq: 310.0, bpQ: 2.5,
                    vibHz: 20.0, vibDepth: 0.018, pan: 0.0, sampleRate: sr
                )
            }, replaceCueTag: 9)

        case .crateScrape:
            let minGap = Int64(sr * 0.092)
            guard totalSamplesRendered - lastCrateScrapeSample >= minGap else { return }
            lastCrateScrapeSample = totalSamplesRendered
            sfxBank.allocateAndConfigure({ v in
                v.configure(
                    cueTag: 10, delaySeconds: 0.000, durationSeconds: 0.23,
                    fStart: 172.0, fEnd: 146.83, sweepRate: 8.5,
                    amp: 0.36, decayRate: 7.8,
                    ratio2: 1.58, amp2: 0.30, ratio3: 2.40, amp3: 0.15,
                    noiseAmp: 0.48, bpFreq: 410.0, bpQ: 2.0,
                    vibHz: 24.0, vibDepth: 0.022, pan: 0.0, sampleRate: sr
                )
            }, replaceCueTag: 10)

        case .hazardSteamDeath:
            // Classic Fireboy & Watergirl elemental quench: deep bass quench + billowing steam hiss
            sfxBank.allocateAndConfigure({ v in
                v.configure(
                    cueTag: 11, delaySeconds: 0.000, durationSeconds: 0.34,
                    fStart: 174.61, fEnd: 58.27, sweepRate: 13.5,
                    amp: 0.42, decayRate: 6.2,
                    ratio2: 1.50, amp2: 0.28, ratio3: 1.0, amp3: 0.0,
                    noiseAmp: 0.32, bpFreq: 360.0, bpQ: 1.8,
                    pan: 0.0, sampleRate: sr
                )
            })
            sfxBank.allocateAndConfigure({ v in
                v.configure(
                    cueTag: 11, delaySeconds: 0.012, durationSeconds: 0.52,
                    fStart: 1040.0, fEnd: 320.0, sweepRate: 4.6,
                    amp: 0.34, decayRate: 3.3,
                    ratio2: 1.41, amp2: 0.15, ratio3: 1.0, amp3: 0.0,
                    noiseAmp: 1.18, bpFreq: 2350.0, bpQ: 1.5,
                    vibHz: 17.0, vibDepth: 0.03, pan: 0.0, sampleRate: sr
                )
            })

        case .doorStoneOpen:
            let minGap = Int64(sr * 0.18)
            guard totalSamplesRendered - lastDoorOpenSample >= minGap else { return }
            lastDoorOpenSample = totalSamplesRendered
            sfxBank.allocateAndConfigure({ v in
                v.configure(
                    cueTag: 12, delaySeconds: 0.000, durationSeconds: 0.48,
                    fStart: 73.42, fEnd: 110.00, sweepRate: 4.2,
                    amp: 0.38, decayRate: 3.4,
                    ratio2: 1.50, amp2: 0.34, ratio3: 2.00, amp3: 0.20,
                    noiseAmp: 0.28, bpFreq: 270.0, bpQ: 2.1,
                    vibHz: 20.0, vibDepth: 0.016, pan: 0.0, sampleRate: sr
                )
            }, replaceCueTag: 12)
            sfxBank.allocateAndConfigure({ v in
                v.configure(
                    cueTag: 12, delaySeconds: 0.055, durationSeconds: 0.46,
                    fStart: 293.66, fEnd: 440.00, sweepRate: 5.5,
                    amp: 0.25, decayRate: 3.1,
                    ratio2: 2.00, amp2: 0.24, ratio3: 3.00, amp3: 0.12,
                    pan: 0.0, sampleRate: sr
                )
            })

        case .levelVictoryFanfare:
            // Triumphant Forest Sanctuary Cadence (D5 -> F5 -> A5 -> C6 -> D6 + warm Dm9 chord)
            spawnFanfareMarimbaNote(delay: 0.00, freq: 587.33, pan: -0.22, sr: sr)
            spawnFanfareMarimbaNote(delay: 0.11, freq: 698.46, pan: -0.08, sr: sr)
            spawnFanfareMarimbaNote(delay: 0.22, freq: 880.00, pan:  0.08, sr: sr)
            spawnFanfareMarimbaNote(delay: 0.33, freq: 1046.50, pan: 0.18, sr: sr)
            spawnFanfareMarimbaNote(delay: 0.45, freq: 1174.66, pan: 0.00, sr: sr)
            sfxBank.allocateAndConfigure({ v in
                v.configure(
                    cueTag: 13, delaySeconds: 0.45, durationSeconds: 0.50,
                    fStart: 293.66, fEnd: 293.66, sweepRate: 0.0,
                    amp: 0.26, decayRate: 3.2,
                    ratio2: 1.50, amp2: 0.34, ratio3: 2.00, amp3: 0.24,
                    pan: 0.0, sampleRate: sr
                )
            })

        case .uiStoneClick:
            // Crisp carved jade/mossy-stone button tap
            sfxBank.allocateAndConfigure({ v in
                v.configure(
                    cueTag: 14, delaySeconds: 0.000, durationSeconds: 0.15,
                    fStart: 495.0, fEnd: 235.0, sweepRate: 42.0,
                    amp: 0.42, decayRate: 14.5,
                    ratio2: 2.00, amp2: 0.28, ratio3: 3.99, amp3: 0.14,
                    noiseAmp: 0.12, bpFreq: 1280.0, bpQ: 3.2,
                    pan: 0.0, sampleRate: sr
                )
            })
        }
    }

    @inline(__always)
    private mutating func spawnEmeraldArpeggioNote(delay: Double, freq: Double, pan: Double, sr: Double) {
        sfxBank.allocateAndConfigure({ v in
            v.configure(
                cueTag: 5, delaySeconds: delay, durationSeconds: 0.44,
                fStart: freq, fEnd: freq, sweepRate: 0.0,
                amp: 0.26, decayRate: 4.5,
                ratio2: 2.00, amp2: 0.24, ratio3: 3.99, amp3: 0.12,
                vibHz: 5.6, vibDepth: 0.0025, pan: pan, sampleRate: sr
            )
        })
    }

    @inline(__always)
    private mutating func spawnFanfareMarimbaNote(delay: Double, freq: Double, pan: Double, sr: Double) {
        sfxBank.allocateAndConfigure({ v in
            v.configure(
                cueTag: 13, delaySeconds: delay, durationSeconds: 0.43,
                fStart: freq, fEnd: freq, sweepRate: 0.0,
                amp: 0.30, decayRate: 4.7,
                ratio2: 2.00, amp2: 0.18, ratio3: 3.99, amp3: 0.24,
                vibHz: 5.4, vibDepth: 0.0025, pan: pan, sampleRate: sr
            )
        })
    }

    @inline(__always)
    private mutating func advanceSequencerStep() {
        let stepIdx = currentStep & 255
        let barIdx = (stepIdx >> 4) & 15
        let drumIdx = stepIdx & 63

        if inTempleChamber {
            let stepSec = TempleScoreTables.chamberStepSeconds

            let mNote = TempleScoreTables.chamberMarimba[stepIdx]
            if mNote > 0 {
                let hz = TempleScoreTables.midiHz[Int(mNote & 0x7F)]
                let pan = (Double(mNote) - 66.0) * 0.030
                let accent = (stepIdx & 3) == 0 ? 0.34 : 0.27
                marimbaBank.trigger(freq: hz, velocity: accent, pan: pan, isKalimba: false, invSR: invSampleRate)
            }

            let kNote = TempleScoreTables.chamberKalimba[stepIdx]
            if kNote > 0 {
                let hz = TempleScoreTables.midiHz[Int(kNote & 0x7F)]
                let pan = ((stepIdx & 2) == 0) ? 0.35 : -0.35
                marimbaBank.trigger(freq: hz, velocity: 0.17, pan: pan, isKalimba: true, invSR: invSampleRate)
            }

            let bNote = TempleScoreTables.chamberBass[stepIdx]
            if bNote > 0 {
                let hz = TempleScoreTables.midiHz[Int(bNote & 0x7F)]
                let accent = (stepIdx & 7) == 0 ? 0.34 : 0.28
                bassVoice.noteOn(freq: hz, velocity: accent, duration: stepSec * 3.6, invSR: invSampleRate)
            }

            let fNote = TempleScoreTables.chamberFluteNotes[stepIdx]
            let fDur = TempleScoreTables.chamberFluteDurations[stepIdx]
            if fNote > 0 && fDur > 0 {
                let hz = TempleScoreTables.midiHz[Int(fNote & 0x7F)]
                soloFlute.noteOn(freq: hz, durationSeconds: Double(fDur) * stepSec * 0.92, velocity: 0.21)
            }

            let drum = TempleScoreTables.chamberDrums[drumIdx]
            if drum > 0 {
                let vel: Double
                switch drum {
                case 1: vel = 0.38
                case 2: vel = 0.25
                case 3: vel = 0.20
                default: vel = ((stepIdx & 1) == 1) ? 0.095 : 0.125
                }
                drumBank.trigger(kind: drum, velocity: vel)
            }

            if (stepIdx & 15) == 0 {
                warmPad.setHarmony(
                    rootMIDI: TempleScoreTables.chamberPadRoots[barIdx],
                    fifthMIDI: TempleScoreTables.chamberPadFifths[barIdx]
                )
            }
            samplesUntilNextStep = max(1, Int(stepSec * sampleRate))
        } else {
            let stepSec = TempleScoreTables.sanctuaryStepSeconds

            let mNote = TempleScoreTables.sanctuaryMarimba[stepIdx]
            if mNote > 0 {
                let hz = TempleScoreTables.midiHz[Int(mNote & 0x7F)]
                let pan = (Double(mNote) - 64.0) * 0.032
                let accent = (stepIdx & 7) == 0 ? 0.33 : 0.25
                marimbaBank.trigger(freq: hz, velocity: accent, pan: pan, isKalimba: false, invSR: invSampleRate)
            }

            let kNote = TempleScoreTables.sanctuaryKalimba[stepIdx]
            if kNote > 0 {
                let hz = TempleScoreTables.midiHz[Int(kNote & 0x7F)]
                let pan = ((stepIdx & 4) == 0) ? -0.34 : 0.34
                marimbaBank.trigger(freq: hz, velocity: 0.18, pan: pan, isKalimba: true, invSR: invSampleRate)
            }

            let bNote = TempleScoreTables.sanctuaryBass[stepIdx]
            if bNote > 0 {
                let hz = TempleScoreTables.midiHz[Int(bNote & 0x7F)]
                bassVoice.noteOn(freq: hz, velocity: 0.31, duration: stepSec * 4.4, invSR: invSampleRate)
            }

            let fNote = TempleScoreTables.sanctuaryFluteNotes[stepIdx]
            let fDur = TempleScoreTables.sanctuaryFluteDurations[stepIdx]
            if fNote > 0 && fDur > 0 {
                let hz = TempleScoreTables.midiHz[Int(fNote & 0x7F)]
                soloFlute.noteOn(freq: hz, durationSeconds: Double(fDur) * stepSec * 0.94, velocity: 0.22)
            }

            let drum = TempleScoreTables.sanctuaryDrums[drumIdx]
            if drum > 0 {
                let vel: Double
                switch drum {
                case 1: vel = 0.36
                case 2: vel = 0.22
                case 3: vel = 0.17
                default: vel = 0.095
                }
                drumBank.trigger(kind: drum, velocity: vel)
            }

            if (stepIdx & 15) == 0 {
                warmPad.setHarmony(
                    rootMIDI: TempleScoreTables.sanctuaryPadRoots[barIdx],
                    fifthMIDI: TempleScoreTables.sanctuaryPadFifths[barIdx]
                )
            }
            samplesUntilNextStep = max(1, Int(stepSec * sampleRate))
        }

        currentStep = (stepIdx + 1) & 255
    }

    @inline(__always)
    private static func softKneeLimit(_ x: Double) -> Float {
        // Smooth rational soft-knee ceiling strictly inside (-0.90, +0.90) -> zero hard clipping
        guard x.isFinite else { return 0.0 }
        let ax = abs(x)
        if ax <= 0.66 {
            return Float(x)
        }
        let excess = ax - 0.66
        let compressed = 0.66 + 0.24 * (excess / (excess + 0.24))
        return Float(x >= 0.0 ? compressed : -compressed)
    }

    @inline(__always)
    private mutating func renderNextStereoFrame() -> (Float, Float, Bool) {
        totalSamplesRendered += 1
        let gain = Double(max(0.0, min(1.0, masterVolume)))
        if gain <= 1e-5 || (!musicEnabled && !sfxEnabled) {
            return (0.0, 0.0, false)
        }

        var mixL = 0.0
        var mixR = 0.0
        var reverbSendL = 0.0
        var reverbSendR = 0.0

        if musicEnabled {
            if samplesUntilNextStep <= 0 {
                advanceSequencerStep()
            }
            samplesUntilNextStep -= 1

            let marimba = marimbaBank.stepAll(dt: invSampleRate, rng: &rng)
            let bass = bassVoice.step(dt: invSampleRate)
            let flute = soloFlute.step(dt: invSampleRate, rng: &rng)
            let drums = drumBank.stepAll(dt: invSampleRate, rng: &rng)
            let padTarget = inTempleChamber ? 0.046 : 0.062
            let pad = warmPad.step(dt: invSampleRate, targetGain: padTarget)

            mixL += marimba.0 + bass.0 + flute.0 + drums.0 + pad.0
            mixR += marimba.1 + bass.1 + flute.1 + drums.1 + pad.1

            reverbSendL += marimba.0 * 0.36 + flute.0 * 0.56 + pad.0 * 0.48 + drums.0 * 0.14 + bass.0 * 0.06
            reverbSendR += marimba.1 * 0.36 + flute.1 * 0.56 + pad.1 * 0.48 + drums.1 * 0.14 + bass.1 * 0.06
        } else {
            let padTail = warmPad.step(dt: invSampleRate, targetGain: 0.0)
            mixL += padTail.0
            mixR += padTail.1
        }

        if sfxEnabled && sfxBank.hasActiveVoices {
            let sfx = sfxBank.stepAll(invSR: invSampleRate, rng: &rng)
            mixL += sfx.0
            mixR += sfx.1
            reverbSendL += sfx.0 * 0.24
            reverbSendR += sfx.1 * 0.24
        }

        let wet = reverb.process(sendL: reverbSendL, sendR: reverbSendR)
        let outL = Self.softKneeLimit((mixL + wet.0 * 0.26) * gain)
        let outR = Self.softKneeLimit((mixR + wet.1 * 0.26) * gain)
        let nonSilent = (abs(outL) > 1e-6) || (abs(outR) > 1e-6)
        return (outL, outR, nonSilent)
    }

    mutating func renderStereoPlanar(
        left: UnsafeMutablePointer<Float>,
        right: UnsafeMutablePointer<Float>,
        frameCount: Int
    ) -> Bool {
        var anySignal = false
        for i in 0..<frameCount {
            let (l, r, active) = renderNextStereoFrame()
            left[i] = l
            right[i] = r
            if active { anySignal = true }
        }
        return anySignal
    }

    mutating func renderStereoInterleaved(
        into buffer: UnsafeMutablePointer<Float>,
        frameCount: Int
    ) -> Bool {
        var anySignal = false
        for i in 0..<frameCount {
            let (l, r, active) = renderNextStereoFrame()
            let base = i * 2
            buffer[base] = l
            buffer[base + 1] = r
            if active { anySignal = true }
        }
        return anySignal
    }

    mutating func renderMono(
        into buffer: UnsafeMutablePointer<Float>,
        frameCount: Int
    ) -> Bool {
        var anySignal = false
        for i in 0..<frameCount {
            let (l, r, active) = renderNextStereoFrame()
            let m = 0.5 * (l + r)
            buffer[i] = m
            if active { anySignal = true }
        }
        return anySignal
    }
}

// MARK: - Public Real-Time & Headless Forest Temple Audio Synthesizer

public final class TempleAudioSynthesizer: @unchecked Sendable {
    public let enableHardwareOutput: Bool
    public let sampleRate: Double

    private let coreLock: OSAllocatedUnfairLock<TempleSynthCore>
    private let lifecycleLock = NSLock()
    private var audioEngine: AVAudioEngine?
    private var sourceNode: AVAudioSourceNode?

    public var musicEnabled: Bool {
        get { coreLock.withLockUnchecked { $0.musicEnabled } }
        set { coreLock.withLockUnchecked { $0.musicEnabled = newValue } }
    }

    public var sfxEnabled: Bool {
        get { coreLock.withLockUnchecked { $0.sfxEnabled } }
        set { coreLock.withLockUnchecked { $0.sfxEnabled = newValue } }
    }

    public var masterVolume: Float {
        get { coreLock.withLockUnchecked { $0.masterVolume } }
        set {
            let clamped = max(0.0, min(1.0, newValue))
            coreLock.withLockUnchecked { $0.masterVolume = clamped }
        }
    }

    public init(enableHardwareOutput: Bool = false, sampleRate: Double = 48_000.0) {
        let validRate = max(8_000.0, sampleRate)
        self.enableHardwareOutput = enableHardwareOutput
        self.sampleRate = validRate
        self.coreLock = OSAllocatedUnfairLock(uncheckedState: TempleSynthCore(sampleRate: validRate))
    }

    deinit {
        stop()
    }

    public func startIfNeeded() {
        // Strict silent background rule: NEVER create or start AVAudioEngine when disabled or in --self-test!
        guard enableHardwareOutput, !CommandLine.arguments.contains("--self-test") else {
            return
        }

        lifecycleLock.lock()
        defer { lifecycleLock.unlock() }

        if let existing = audioEngine, existing.isRunning {
            return
        }

        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2) else {
            return
        }

        let lockRef = self.coreLock
        let node = AVAudioSourceNode(format: format) { isSilence, _, frameCount, audioBufferList -> OSStatus in
            let ablPointer = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let frames = Int(frameCount)
            guard frames > 0, let firstBuffer = ablPointer.first, let firstRaw = firstBuffer.mData else {
                isSilence.pointee = ObjCBool(true)
                return OSStatus(0)
            }

            let byteCount = frames * MemoryLayout<Float>.stride
            let hasSignal: Bool

            if ablPointer.count >= 2, let rightRaw = ablPointer[1].mData {
                let leftPtr = firstRaw.assumingMemoryBound(to: Float.self)
                let rightPtr = rightRaw.assumingMemoryBound(to: Float.self)
                hasSignal = lockRef.withLockUnchecked { core in
                    core.renderStereoPlanar(left: leftPtr, right: rightPtr, frameCount: frames)
                }
                if !hasSignal {
                    memset(firstRaw, 0, byteCount)
                    memset(rightRaw, 0, byteCount)
                }
                if ablPointer.count > 2 {
                    for ch in 2..<ablPointer.count {
                        if let extraRaw = ablPointer[ch].mData {
                            memset(extraRaw, 0, byteCount)
                        }
                    }
                }
            } else if Int(firstBuffer.mNumberChannels) == 2 {
                let interleavedPtr = firstRaw.assumingMemoryBound(to: Float.self)
                hasSignal = lockRef.withLockUnchecked { core in
                    core.renderStereoInterleaved(into: interleavedPtr, frameCount: frames)
                }
                if !hasSignal {
                    memset(firstRaw, 0, byteCount * 2)
                }
            } else {
                let monoPtr = firstRaw.assumingMemoryBound(to: Float.self)
                hasSignal = lockRef.withLockUnchecked { core in
                    core.renderMono(into: monoPtr, frameCount: frames)
                }
                if !hasSignal {
                    memset(firstRaw, 0, byteCount)
                }
            }

            if !hasSignal {
                isSilence.pointee = ObjCBool(true)
            }
            return OSStatus(0)
        }

        let engine = AVAudioEngine()
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        engine.prepare()
        do {
            try engine.start()
            self.sourceNode = node
            self.audioEngine = engine
        } catch {
            engine.detach(node)
            self.sourceNode = nil
            self.audioEngine = nil
        }
    }

    public func stop() {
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

        coreLock.withLockUnchecked { core in
            core.resetPlayback()
        }
    }

    public func setMusicMode(inTempleChamber: Bool) {
        coreLock.withLockUnchecked { core in
            core.setMusicMode(inTempleChamber: inTempleChamber)
        }
    }

    public func trigger(_ cue: TempleAudioCue) {
        coreLock.withLockUnchecked { core in
            core.triggerCue(cue)
        }
    }

    public func trigger(_ cues: [TempleAudioCue]) {
        guard !cues.isEmpty else { return }
        coreLock.withLockUnchecked { core in
            for cue in cues {
                core.triggerCue(cue)
            }
        }
    }

    /// Offline headless stereo-interleaved rendering (L0, R0, L1, R1, ...) — never touches audio hardware.
    public func renderOfflineStereoInterleaved(frameCount: Int) -> [Float] {
        guard frameCount > 0 else { return [] }
        let totalFloats = frameCount * 2
        return [Float](unsafeUninitializedCapacity: totalFloats) { buffer, initializedCount in
            if let base = buffer.baseAddress {
                _ = coreLock.withLockUnchecked { core in
                    core.renderStereoInterleaved(into: base, frameCount: frameCount)
                }
            }
            initializedCount = totalFloats
        }
    }

    /// Offline headless verification of both Forest Temple BGM arrangements and all 14 procedural SFX cues (16 total).
    public static func runSilentDiagnostics() -> [TempleAudioCheckReport] {
        let sr = 48_000.0
        var reports: [TempleAudioCheckReport] = []
        reports.reserveCapacity(2 + TempleAudioCue.allCases.count)

        // 1. Sanctuary BGM (Title & 32-Node Temple Map)
        do {
            let dur = 4.0
            let synth = TempleAudioSynthesizer(enableHardwareOutput: false, sampleRate: sr)
            synth.musicEnabled = true
            synth.sfxEnabled = false
            synth.setMusicMode(inTempleChamber: false)
            let pcm = synth.renderOfflineStereoInterleaved(frameCount: Int(sr * dur))
            reports.append(evaluatePCM(name: "forest_temple_sanctuary_bgm", category: "BGM", durationSeconds: dur, stereoInterleaved: pcm))
        }

        // 2. Chamber BGM (32 Puzzle Chambers)
        do {
            let dur = 4.0
            let synth = TempleAudioSynthesizer(enableHardwareOutput: false, sampleRate: sr)
            synth.musicEnabled = true
            synth.sfxEnabled = false
            synth.setMusicMode(inTempleChamber: true)
            let pcm = synth.renderOfflineStereoInterleaved(frameCount: Int(sr * dur))
            reports.append(evaluatePCM(name: "forest_temple_chamber_bgm", category: "BGM", durationSeconds: dur, stereoInterleaved: pcm))
        }

        // 3..16. All 14 TempleAudioCue procedural SFX isolated (musicEnabled = false)
        for cue in TempleAudioCue.allCases {
            let dur = diagnosticDuration(for: cue)
            let synth = TempleAudioSynthesizer(enableHardwareOutput: false, sampleRate: sr)
            synth.musicEnabled = false
            synth.sfxEnabled = true
            synth.trigger(cue)
            let pcm = synth.renderOfflineStereoInterleaved(frameCount: Int(sr * dur))
            reports.append(evaluatePCM(name: cue.rawValue, category: "SFX", durationSeconds: dur, stereoInterleaved: pcm))
        }

        return reports
    }

    private static func diagnosticDuration(for cue: TempleAudioCue) -> Double {
        switch cue {
        case .pickupGreenDiamond:
            return 0.70
        case .hazardSteamDeath, .doorStoneOpen:
            return 0.65
        case .levelVictoryFanfare:
            return 0.95
        case .pickupFireGem, .pickupWaterGem:
            return 0.50
        case .uiStoneClick:
            return 0.40
        case .jumpFireboy, .jumpWatergirl, .leverToggle, .buttonPress, .buttonRelease, .platformSlideTick, .crateScrape:
            return 0.45
        }
    }

    private static func evaluatePCM(
        name: String,
        category: String,
        durationSeconds: Double,
        stereoInterleaved: [Float]
    ) -> TempleAudioCheckReport {
        guard !stereoInterleaved.isEmpty else {
            return TempleAudioCheckReport(
                name: name,
                category: category,
                durationSeconds: durationSeconds,
                rmsAmplitude: 0.0,
                peakAmplitude: 0.0,
                clippedSamples: 0,
                passed: false
            )
        }

        var sumSquares = 0.0
        var peak = 0.0
        var clipped = 0

        for sample in stereoInterleaved {
            let val = Double(sample)
            guard val.isFinite else {
                return TempleAudioCheckReport(
                    name: name,
                    category: category,
                    durationSeconds: durationSeconds,
                    rmsAmplitude: 0.0,
                    peakAmplitude: 1.0,
                    clippedSamples: 1,
                    passed: false
                )
            }
            sumSquares += val * val
            let absVal = abs(val)
            if absVal > peak {
                peak = absVal
            }
            if absVal >= 0.999 {
                clipped += 1
            }
        }

        let rms = Foundation.sqrt(sumSquares / Double(stereoInterleaved.count))
        let passed = (rms > 0.005) && (peak < 0.99) && (clipped == 0)

        return TempleAudioCheckReport(
            name: name,
            category: category,
            durationSeconds: durationSeconds,
            rmsAmplitude: (rms * 10_000.0).rounded() / 10_000.0,
            peakAmplitude: (peak * 10_000.0).rounded() / 10_000.0,
            clippedSamples: clipped,
            passed: passed
        )
    }
}
