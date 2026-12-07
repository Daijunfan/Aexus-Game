import Foundation
@preconcurrency import AVFoundation
import PvZHybridCore

public enum BGMTrackKind: String, CaseIterable, Sendable {
    case title = "title"
    case day = "day"
    case night = "night"
    case pool = "pool"
    case fog = "fog"
    case roof = "roof"
    case challenge = "challenge"
    case blindBox = "blindbox"
    case boss = "boss"
}

public struct AudioDiagnosticsReport: Codable, Sendable {
    public var bgmTracksVerified: Int
    public var sfxCuesVerified: Int
    public var clippedSamples: Int
    public var bundledAudioFilesFound: Int
    public var hardwareOutputStartedInHeadless: Bool
    public var healthy: Bool
}

public final class HybridAudioEngine: @unchecked Sendable {
    public static let shared = HybridAudioEngine()

    public var isMuted: Bool = false {
        didSet {
            bgmPlayer?.volume = isMuted ? 0.0 : 0.52
        }
    }

    public private(set) var isHeadlessSilent: Bool
    private var audioEngine: AVAudioEngine?
    private var bgmPlayer: AVAudioPlayerNode?
    private var sfxPlayers: [AVAudioPlayerNode] = []
    private var nextSfxIndex: Int = 0
    private var currentBGM: BGMTrackKind?

    private var bgmBuffers: [BGMTrackKind: AVAudioPCMBuffer] = [:]
    private var sfxBuffers: [AudioCueEvent: AVAudioPCMBuffer] = [:]
    private let sampleRate: Double = 44_100
    private let format: AVAudioFormat

    private init() {
        let args = CommandLine.arguments
        let env = ProcessInfo.processInfo.environment
        let procName = ProcessInfo.processInfo.processName.lowercased()
        let envMute = env["PVZ_HYBRID_MUTE"] == "1"
        let isXCTest = env["XCTestConfigurationFilePath"] != nil ||
            env["XCTestBundlePath"] != nil ||
            env["XCTestSessionIdentifier"] != nil ||
            NSClassFromString("XCTestCase") != nil ||
            procName.contains("xctest") ||
            procName.contains("testing-helper")
        let cliHeadless = procName == "pvz-hybrid" || args.contains {
            ["--self-test", "self-test", "snapshot", "snapshot-suite", "simulate", "verify-hybrids", "verify-mechanics", "verify-cheats", "verify-modes", "audio-check", "bench", "render-icon", "list-hybrids", "list-plants", "list-zombies", "list-stages"].contains($0)
        }
        self.isHeadlessSilent = envMute || isXCTest || cliHeadless
        self.format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2)!
        preloadAudioBuffers()
    }

    private static func candidateAudioDirs() -> [URL] {
        var dirs: [URL] = []
        if let res = Bundle.main.resourceURL?.appendingPathComponent("Audio") {
            dirs.append(res)
        }
        let execURL = URL(fileURLWithPath: CommandLine.arguments.first ?? "")
        dirs.append(execURL.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Resources/Audio"))
        dirs.append(URL(fileURLWithPath: "/Applications/PvZ Hybrid.app/Contents/Resources/Audio"))
        return dirs
    }

    private func loadCompressedAudioBuffer(named stem: String) -> AVAudioPCMBuffer? {
        for dir in Self.candidateAudioDirs() {
            for ext in ["m4a", "caf", "wav", "ogg"] {
                let url = dir.appendingPathComponent("\(stem).\(ext)")
                guard FileManager.default.isReadableFile(atPath: url.path),
                      let file = try? AVAudioFile(forReading: url) else { continue }
                let frameCount = AVAudioFrameCount(min(file.length, 44_100 * 95))
                guard frameCount > 0,
                      let srcBuf = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: frameCount),
                      (try? file.read(into: srcBuf, frameCount: frameCount)) != nil else { continue }

                if file.processingFormat.sampleRate == sampleRate && file.processingFormat.channelCount == 2 {
                    return srcBuf
                }
                if let converter = AVAudioConverter(from: file.processingFormat, to: format) {
                    let ratio = sampleRate / max(1.0, file.processingFormat.sampleRate)
                    let outCap = AVAudioFrameCount(Double(srcBuf.frameLength) * ratio) + 64
                    if let outBuf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: outCap) {
                        final class OneShotFlag: @unchecked Sendable { var used = false }
                        let flag = OneShotFlag()
                        var err: NSError?
                        converter.convert(to: outBuf, error: &err) { _, outStatus in
                            if flag.used {
                                outStatus.pointee = .endOfStream
                                return nil
                            }
                            flag.used = true
                            outStatus.pointee = .haveData
                            return srcBuf
                        }
                        if outBuf.frameLength > 0 { return outBuf }
                    }
                }
            }
        }
        return nil
    }

    private func preloadAudioBuffers() {
        for track in BGMTrackKind.allCases {
            if let real = loadCompressedAudioBuffer(named: "bgm_\(track.rawValue)") {
                bgmBuffers[track] = real
            } else {
                bgmBuffers[track] = synthesizeClassicStyleBGM(for: track)
            }
        }

        let cueMap: [(AudioCueEvent, String)] = [
            (.plant, "sfx_plant"),
            (.shovel, "sfx_shovel"),
            (.collectSun, "sfx_points"),
            (.collectCoin, "sfx_coin"),
            (.collectDiamond, "sfx_chime"),
            (.peaHit, "sfx_splat"),
            (.fireIgnite, "sfx_firepea"),
            (.frostHit, "sfx_frozen"),
            (.melonImpact, "sfx_melonimpact"),
            (.explosion, "sfx_cherrybomb"),
            (.doomExplosion, "sfx_doomshroom"),
            (.cobLaunch, "sfx_coblaunch"),
            (.hypnoMindControl, "sfx_mindcontrolled"),
            (.giftBoxOpen, "sfx_prize"),
            (.chomp, "sfx_chomp"),
            (.magnetSteal, "sfx_magnetshroom"),
            (.hugeWave, "sfx_hugewave"),
            (.finalWave, "sfx_finalwave"),
            (.gargantuarThump, "sfx_gargantuar_thump"),
            (.zomboniEngine, "sfx_zamboni"),
            (.lawnMower, "sfx_lawnmower"),
            (.victory, "sfx_winmusic"),
            (.defeat, "sfx_losemusic"),
            (.buttonClick, "sfx_buttonclick"),
            (.buzzer, "sfx_buzzer")
        ]

        for (cue, fileStem) in cueMap {
            if let real = loadCompressedAudioBuffer(named: fileStem) {
                sfxBuffers[cue] = real
            } else {
                sfxBuffers[cue] = synthesizeFallbackSFX(for: cue)
            }
        }
    }

    private func ensureLiveHardwareStarted() {
        guard !isHeadlessSilent, audioEngine == nil else { return }
        let eng = AVAudioEngine()
        let bgm = AVAudioPlayerNode()
        eng.attach(bgm)
        eng.connect(bgm, to: eng.mainMixerNode, format: format)

        var pool: [AVAudioPlayerNode] = []
        for _ in 0..<8 {
            let node = AVAudioPlayerNode()
            eng.attach(node)
            eng.connect(node, to: eng.mainMixerNode, format: format)
            pool.append(node)
        }

        do {
            try eng.start()
            bgm.volume = isMuted ? 0.0 : 0.52
            self.audioEngine = eng
            self.bgmPlayer = bgm
            self.sfxPlayers = pool
        } catch {
            self.audioEngine = nil
        }
    }

    public func playBGM(_ track: BGMTrackKind) {
        guard !isHeadlessSilent else {
            currentBGM = track
            return
        }
        if currentBGM == track, bgmPlayer?.isPlaying == true { return }
        ensureLiveHardwareStarted()
        guard let bgmPlayer, let buf = bgmBuffers[track] else { return }
        currentBGM = track
        bgmPlayer.stop()
        bgmPlayer.volume = isMuted ? 0.0 : 0.52
        bgmPlayer.scheduleBuffer(buf, at: nil, options: .loops, completionHandler: nil)
        bgmPlayer.play()
    }

    public func playBGMForStage(_ stage: StageDefinition) {
        if stage.bossStage {
            playBGM(.boss)
        } else if stage.mode == .challenge {
            playBGM(.challenge)
        } else if stage.mode == .blindBox {
            playBGM(.blindBox)
        } else {
            switch stage.scene {
            case .day: playBGM(.day)
            case .night: playBGM(.night)
            case .pool: playBGM(.pool)
            case .fog: playBGM(.fog)
            case .roof: playBGM(.roof)
            case .boss: playBGM(.boss)
            }
        }
    }

    public func playCue(_ cue: AudioCueEvent) {
        guard !isHeadlessSilent, !isMuted else { return }
        ensureLiveHardwareStarted()
        guard !sfxPlayers.isEmpty, let buf = sfxBuffers[cue] else { return }
        let player = sfxPlayers[nextSfxIndex % sfxPlayers.count]
        nextSfxIndex += 1
        player.stop()
        player.volume = 0.72
        player.scheduleBuffer(buf, at: nil, options: [], completionHandler: nil)
        player.play()
    }

    public func runDiagnostics() -> AudioDiagnosticsReport {
        var clipped = 0
        for buf in bgmBuffers.values {
            clipped += countClipped(buf)
        }
        for buf in sfxBuffers.values {
            clipped += countClipped(buf)
        }

        var bundledCount = 0
        for dir in Self.candidateAudioDirs() {
            if let items = try? FileManager.default.contentsOfDirectory(atPath: dir.path) {
                bundledCount = max(bundledCount, items.filter { $0.hasSuffix(".m4a") || $0.hasSuffix(".caf") }.count)
            }
        }

        return AudioDiagnosticsReport(
            bgmTracksVerified: bgmBuffers.count,
            sfxCuesVerified: sfxBuffers.count,
            clippedSamples: clipped,
            bundledAudioFilesFound: bundledCount,
            hardwareOutputStartedInHeadless: audioEngine?.isRunning ?? false,
            healthy: bgmBuffers.count == BGMTrackKind.allCases.count && sfxBuffers.count >= 20 && clipped == 0 && !(audioEngine?.isRunning ?? false)
        )
    }

    private func countClipped(_ buf: AVAudioPCMBuffer) -> Int {
        guard let ch0 = buf.floatChannelData?[0] else { return 0 }
        let len = Int(buf.frameLength)
        var c = 0
        for i in stride(from: 0, to: len, by: 16) {
            if abs(ch0[i]) > 1.001 { c += 1 }
        }
        return c
    }

    // Clean, non-clipping procedural fallback synthesis in Laura Shigihara's minor/major pizzicato + bass style
    private func synthesizeClassicStyleBGM(for track: BGMTrackKind) -> AVAudioPCMBuffer {
        let seconds = 8.0
        let frames = AVAudioFrameCount(sampleRate * seconds)
        let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
        buf.frameLength = frames
        let l = buf.floatChannelData![0]
        let r = buf.floatChannelData![1]

        let scaleNotes: [Double]
        switch track {
        case .day, .title: scaleNotes = [220.0, 261.63, 293.66, 329.63, 392.0, 440.0, 329.63, 261.63]
        case .night, .fog: scaleNotes = [196.0, 233.08, 261.63, 293.66, 311.13, 293.66, 261.63, 233.08]
        case .pool: scaleNotes = [246.94, 293.66, 329.63, 369.99, 440.0, 369.99, 329.63, 293.66]
        case .roof: scaleNotes = [261.63, 311.13, 349.23, 392.0, 466.16, 392.0, 349.23, 311.13]
        case .challenge, .blindBox, .boss: scaleNotes = [164.81, 196.0, 220.0, 246.94, 261.63, 329.63, 293.66, 246.94]
        }

        let stepDur = 0.25
        for i in 0..<Int(frames) {
            let t = Double(i) / sampleRate
            let step = Int(t / stepDur)
            let localT = t - Double(step) * stepDur
            let freq = scaleNotes[step % scaleNotes.count]
            let env = exp(-localT * 9.0)
            let lead = sin(2.0 * .pi * freq * t) * 0.22 * env + sin(4.0 * .pi * freq * t) * 0.08 * env
            let bass = sin(2.0 * .pi * (freq * 0.5) * t) * 0.18 * exp(-localT * 4.5)
            let sample = Float(max(-0.85, min(0.85, lead + bass)))
            l[i] = sample
            r[i] = sample * 0.96
        }
        return buf
    }

    private func synthesizeFallbackSFX(for cue: AudioCueEvent) -> AVAudioPCMBuffer {
        let dur: Double = (cue == .doomExplosion || cue == .explosion || cue == .victory) ? 0.55 : 0.18
        let frames = AVAudioFrameCount(sampleRate * dur)
        let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
        buf.frameLength = frames
        let l = buf.floatChannelData![0]
        let r = buf.floatChannelData![1]

        let baseFreq: Double
        switch cue {
        case .collectSun, .collectCoin, .collectDiamond, .victory: baseFreq = 660
        case .doomExplosion, .explosion, .gargantuarThump: baseFreq = 95
        case .frostHit: baseFreq = 880
        case .buzzer, .defeat: baseFreq = 160
        default: baseFreq = 340
        }

        for i in 0..<Int(frames) {
            let t = Double(i) / sampleRate
            let env = exp(-t * (1.0 / dur) * 3.5)
            let s = Float(sin(2.0 * .pi * (baseFreq + t * 120.0) * t) * 0.38 * env)
            l[i] = s
            r[i] = s
        }
        return buf
    }
}
