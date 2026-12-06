import AVFoundation
import Foundation
import FusionCore
import FusionAssets

// MARK: - Dynamic PopCap-Style Audio & Procedural BGM Mixer (Zero CoreAudio Allocation in Headless/Test)

public struct AudioDiagnosticsReport: Codable, Sendable {
    public let isHeadlessMuted: Bool
    public let bundledSfxCount: Int
    public let verifiedCueMappings: Int
    public let proceduralChordSamples: Int
    public let bgmLoopSamples: Int
    public let clippedSamples: Int
    public let healthy: Bool
}

public final class FusionSoundEngine: @unchecked Sendable {
    public static let shared = FusionSoundEngine()

    public var isUserMuted: Bool = false {
        didSet {
            if isUserMuted { stopBackgroundMusic() }
        }
    }
    public let isHeadlessSilent: Bool

    private var playerPool: [String: [AVAudioPlayer]] = [:]
    private var bgmPlayer: AVAudioPlayer?
    private let lock = NSLock()

    public init(forceHeadless: Bool = false) {
        let args = CommandLine.arguments
        let env = ProcessInfo.processInfo.environment
        let exeName = URL(fileURLWithPath: args.first ?? "").lastPathComponent

        let headlessTokens: Set<String> = [
            "--self-test", "self-test", "snapshot", "snapshot-suite", "render-icon",
            "--headless", "--mute", "list-plants", "list-recipes",
            "verify-fusions", "verify-modes", "verify-trainer",
            "simulate", "audio-check", "bench", "--help", "-h"
        ]
        let truthy: Set<String> = ["1", "true", "yes", "on"]
        let muteEnv = truthy.contains((env["PVZ_FUSION_MUTE"] ?? "").lowercased())
            || truthy.contains((env["PVZ_FUSION_HEADLESS"] ?? "").lowercased())
        let isTestRunner = env["XCTestConfigurationFilePath"] != nil
            || env["XCTestBundlePath"] != nil
            || exeName.contains("PackageTests")
            || exeName.contains("testing-helper")
            || exeName.lowercased().contains("xctest")
        let isCLIBinary = (exeName == "pvz-fusion" || exeName == "PvZFusionCLI")
        let hasHeadlessArg = args.dropFirst().contains { arg in
            let key = arg.split(separator: "=", maxSplits: 1).first.map(String.init) ?? arg
            return headlessTokens.contains(key)
        }

        self.isHeadlessSilent = forceHeadless || muteEnv || isTestRunner || isCLIBinary || hasHeadlessArg
    }

    public var effectiveMuted: Bool {
        isHeadlessSilent || isUserMuted
    }

    public func play(_ cue: AudioCue) {
        guard !effectiveMuted else { return }
        let sfxName = Self.mapCueToSfxName(cue)
        guard let url = MediaAtlas.shared.audioURL(sfxName) else { return }

        lock.lock()
        defer { lock.unlock() }

        var list = playerPool[sfxName] ?? []
        if let idle = list.first(where: { !$0.isPlaying }) {
            idle.currentTime = 0
            idle.volume = (cue == .fusionUltimate) ? 0.92 : 0.72
            idle.play()
            return
        }
        if list.count < 4, let player = try? AVAudioPlayer(contentsOf: url) {
            player.volume = (cue == .fusionUltimate) ? 0.92 : 0.72
            player.prepareToPlay()
            player.play()
            list.append(player)
            playerPool[sfxName] = list
        }
    }

    public func startBackgroundMusicIfInteractive() {
        guard !effectiveMuted else { return }
        lock.lock()
        defer { lock.unlock() }
        if bgmPlayer?.isPlaying == true { return }
        let wavData = Self.synthesizePopCapLawnLoopWAV(seconds: 8.0)
        if let p = try? AVAudioPlayer(data: wavData) {
            p.numberOfLoops = -1
            p.volume = 0.28
            p.prepareToPlay()
            p.play()
            bgmPlayer = p
        }
    }

    public func stopBackgroundMusic() {
        lock.lock()
        defer { lock.unlock() }
        bgmPlayer?.stop()
    }

    public static func mapCueToSfxName(_ cue: AudioCue) -> String {
        switch cue {
        case .plant: return "plant2"
        case .fusionNormal: return "chime"
        case .fusionUltimate: return "finalwave"
        case .sunCollect: return "points"
        case .cherryExplosion: return "cherrybomb"
        case .doomExplosion: return "coblaunch"
        case .iceFreeze: return "frozen"
        case .jalapenoFire: return "jalapeno"
        case .chomp: return "chomp"
        case .hitSplat: return "splat"
        case .shieldHit: return "shieldhit"
        case .cobLaunch: return "coblaunch"
        case .hypnosis: return "mindcontrolled"
        case .shovel: return "shovel"
        case .buzzer: return "buzzer"
        case .waveSiren: return "awooga"
        case .victory: return "winmusic"
        case .defeat: return "losemusic"
        }
    }

    public static func synthesizePopCapLawnLoopWAV(seconds: Double = 8.0) -> Data {
        let sr = 22050
        let totalSamples = Int(Double(sr) * seconds)
        let melodyHz: [Double] = [
            440.0, 523.25, 659.25, 587.33, 523.25, 493.88, 440.0, 392.0,
            440.0, 523.25, 698.46, 659.25, 587.33, 523.25, 493.88, 659.25
        ]
        let bassHz: [Double] = [
            110.0, 110.0, 130.81, 130.81, 146.83, 146.83, 123.47, 164.81,
            110.0, 110.0, 174.61, 174.61, 146.83, 130.81, 123.47, 164.81
        ]
        let stepDur = seconds / Double(melodyHz.count)
        var pcm = [Int16](repeating: 0, count: totalSamples)

        for i in 0..<totalSamples {
            let t = Double(i) / Double(sr)
            let idx = min(melodyHz.count - 1, Int(t / stepDur))
            let localT = t - Double(idx) * stepDur
            let leadEnv = exp(-5.2 * localT)
            let bassEnv = exp(-3.4 * localT)
            let lead = sin(2.0 * .pi * melodyHz[idx] * localT) * 0.22 * leadEnv
                + sin(4.0 * .pi * melodyHz[idx] * localT) * 0.06 * leadEnv
            let bass = sin(2.0 * .pi * bassHz[idx] * localT) * 0.20 * bassEnv
            let mixed = max(-0.95, min(0.95, lead + bass))
            pcm[i] = Int16(mixed * 32767.0)
        }

        var data = Data()
        let dataBytes = UInt32(totalSamples * 2)
        let riffSize = 36 + dataBytes
        data.append("RIFF".data(using: .ascii)!)
        var leRiff = riffSize.littleEndian; withUnsafeBytes(of: &leRiff) { data.append(contentsOf: $0) }
        data.append("WAVEfmt ".data(using: .ascii)!)
        var fmtLen: UInt32 = 16; withUnsafeBytes(of: &fmtLen) { data.append(contentsOf: $0) }
        var audioFmt: UInt16 = 1; withUnsafeBytes(of: &audioFmt) { data.append(contentsOf: $0) }
        var channels: UInt16 = 1; withUnsafeBytes(of: &channels) { data.append(contentsOf: $0) }
        var sampleRateLE = UInt32(sr).littleEndian; withUnsafeBytes(of: &sampleRateLE) { data.append(contentsOf: $0) }
        var byteRate = UInt32(sr * 2).littleEndian; withUnsafeBytes(of: &byteRate) { data.append(contentsOf: $0) }
        var blockAlign: UInt16 = 2; withUnsafeBytes(of: &blockAlign) { data.append(contentsOf: $0) }
        var bits: UInt16 = 16; withUnsafeBytes(of: &bits) { data.append(contentsOf: $0) }
        data.append("data".data(using: .ascii)!)
        var leData = dataBytes.littleEndian; withUnsafeBytes(of: &leData) { data.append(contentsOf: $0) }
        pcm.withUnsafeBufferPointer { buf in
            data.append(UnsafeBufferPointer(start: UnsafeRawPointer(buf.baseAddress!)?.assumingMemoryBound(to: UInt8.self), count: Int(dataBytes)))
        }
        return data
    }

    public func runSilentDiagnostics() -> AudioDiagnosticsReport {
        let files = MediaAtlas.shared.allAudioFiles()
        let allCues: [AudioCue] = [
            .plant, .fusionNormal, .fusionUltimate, .sunCollect, .cherryExplosion,
            .doomExplosion, .iceFreeze, .jalapenoFire, .chomp, .hitSplat,
            .shieldHit, .cobLaunch, .hypnosis, .shovel, .buzzer, .waveSiren, .victory, .defeat
        ]
        var verified = 0
        for c in allCues {
            if MediaAtlas.shared.audioURL(Self.mapCueToSfxName(c)) != nil {
                verified += 1
            }
        }
        let sampleRate = 44100
        let count = sampleRate / 2
        let freqs = [523.25, 659.25, 783.99, 1046.50]
        var clipped = 0
        for i in 0..<count {
            let t = Double(i) / Double(sampleRate)
            let env = exp(-4.5 * t)
            var s = 0.0
            for f in freqs { s += sin(2.0 * .pi * f * t) * 0.18 * env }
            if abs(s) > 0.999 { clipped += 1 }
        }
        let bgm = Self.synthesizePopCapLawnLoopWAV(seconds: 2.0)
        return AudioDiagnosticsReport(
            isHeadlessMuted: self.isHeadlessSilent,
            bundledSfxCount: files.count,
            verifiedCueMappings: verified,
            proceduralChordSamples: count,
            bgmLoopSamples: max(0, (bgm.count - 44) / 2),
            clippedSamples: clipped,
            healthy: self.isHeadlessSilent && files.count >= 25 && verified == allCues.count && clipped == 0 && bgm.count > 44000
        )
    }
}
