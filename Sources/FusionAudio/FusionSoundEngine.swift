@preconcurrency import AVFoundation
import Foundation
import FusionCore
import FusionAssets

private final class ConverterFeedState: @unchecked Sendable {
    let buffer: AVAudioPCMBuffer
    var consumed: Bool = false
    init(buffer: AVAudioPCMBuffer) { self.buffer = buffer }
}

public struct AudioDiagnosticsReport: Codable, Sendable {
    public let loadedPopCapEffectsCount: Int
    public let proceduralFusionBuffersReady: Bool
    public let isMutedForHeadlessOrTest: Bool
    public let peakAmplitudeWithinBounds: Bool
}

public final class FusionSoundEngine: @unchecked Sendable {
    public static let shared = FusionSoundEngine()

    public var isMuted: Bool
    private let isHeadlessTest: Bool
    private var engine: AVAudioEngine?
    private var configChangeObserver: NSObjectProtocol?
    private var playerPool: [AVAudioPlayerNode] = []
    private var bgmNode: AVAudioPlayerNode?
    private var buffers: [String: AVAudioPCMBuffer] = [:]
    private var nextPoolIndex: Int = 0
    private let format = AVAudioFormat(standardFormatWithSampleRate: 22050, channels: 1)!

    public init(forceHeadlessMute: Bool = false) {
        let args = CommandLine.arguments
        let env = ProcessInfo.processInfo.environment
        let exeName = URL(fileURLWithPath: args.first ?? "").lastPathComponent
        let headlessCommands: Set<String> = [
            "--self-test", "self-test", "snapshot", "snapshot-suite", "render-icon",
            "list-plants", "list-recipes", "verify-fusions", "verify-modes",
            "verify-trainer", "simulate", "audio-check", "bench", "--headless", "--mute"
        ]
        let truthy: Set<String> = ["1", "true", "yes", "on"]
        let envMuted = truthy.contains((env["PVZ_FUSION_MUTE"] ?? "").lowercased())
            || truthy.contains((env["PVZ_FUSION_HEADLESS"] ?? "").lowercased())
        let isTestRunner = env["XCTestConfigurationFilePath"] != nil
            || env["XCTestBundlePath"] != nil
            || exeName.contains("PackageTests")
            || exeName.contains("swiftpm-testing-helper")
            || exeName == "pvz-fusion"
        let hasHeadlessArg = args.dropFirst().contains { headlessCommands.contains($0) }

        let autoSilent = forceHeadlessMute || envMuted || isTestRunner || hasHeadlessArg
        self.isHeadlessTest = autoSilent
        self.isMuted = autoSilent

        preloadAllBuffers()
        if !autoSilent {
            setupHardwareEngine()
        }
    }

    private func preloadAllBuffers() {
        let stems = [
            "plant1", "plant2", "points", "cherrybomb", "chomp", "splat", "splat2",
            "frozen", "ignite", "jalapeno", "coblaunch", "melonimpact", "shieldhit",
            "plastichit", "groan", "siren", "awooga", "finalwave", "winmusic",
            "losemusic", "chime", "buttonclick", "seedlift", "buzzer", "mindcontrolled",
            "puff", "shovel", "butter", "doomshroom"
        ]
        for stem in stems {
            if let url = FusionMediaStore.shared.audioURL(stem),
               let file = try? AVAudioFile(forReading: url),
               let pcm = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(file.length + 1024)) {
                if let srcBuf = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
                   (try? file.read(into: srcBuf)) != nil {
                    if file.processingFormat.sampleRate == 22050 && file.processingFormat.channelCount == 1 {
                        buffers[stem] = srcBuf
                    } else if let conv = AVAudioConverter(from: file.processingFormat, to: format) {
                        let feed = ConverterFeedState(buffer: srcBuf)
                        conv.convert(to: pcm, error: nil) { _, outStatus in
                            if feed.consumed { outStatus.pointee = .endOfStream; return nil }
                            feed.consumed = true
                            outStatus.pointee = .haveData
                            return feed.buffer
                        }
                        buffers[stem] = pcm
                    }
                }
            }
        }

        // Synthesize crisp PopCap-style harmonic Fusion Evolution Chimes & Lawn BGM loop
        buffers["fusion_emerald"] = synthesizeChord(freqs: [523.25, 659.25, 783.99, 1046.50], duration: 0.42, gain: 0.28)
        buffers["fusion_ultimate"] = synthesizeChord(freqs: [440.0, 554.37, 659.25, 880.0, 1108.73, 1318.51], duration: 0.72, gain: 0.34)
        buffers["lawn_bgm_loop"] = synthesizePopCapStyleLawnLoop()
    }

    private func synthesizeChord(freqs: [Double], duration: Double, gain: Float) -> AVAudioPCMBuffer {
        let frames = AVAudioFrameCount(duration * 22050)
        let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
        buf.frameLength = frames
        let ptr = buf.floatChannelData![0]
        for i in 0..<Int(frames) {
            let t = Double(i) / 22050.0
            let env = exp(-t * 4.2) * min(1.0, t * 55.0)
            var s = 0.0
            for (idx, f) in freqs.enumerated() {
                let delay = Double(idx) * 0.035
                if t >= delay {
                    let lt = t - delay
                    s += sin(2.0 * .pi * f * lt) * exp(-lt * 3.8)
                }
            }
            ptr[i] = Float(s / Double(max(1, freqs.count))) * gain * Float(env)
        }
        return buf
    }

    private func synthesizePopCapStyleLawnLoop() -> AVAudioPCMBuffer {
        // Playful pizzicato minor-march inspired by Grasswalk cadence (8-bar loop, 12.8s)
        let bpm = 112.0
        let beatSec = 60.0 / bpm
        let totalBeats = 16
        let duration = Double(totalBeats) * beatSec
        let frames = AVAudioFrameCount(duration * 22050)
        let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
        buf.frameLength = frames
        let ptr = buf.floatChannelData![0]

        let melody: [Double] = [
            220.0, 261.63, 329.63, 440.0, 415.30, 329.63, 261.63, 329.63,
            246.94, 293.66, 349.23, 493.88, 440.0, 329.63, 293.66, 246.94
        ]
        let bass: [Double] = [
            110.0, 164.81, 110.0, 164.81, 103.83, 164.81, 110.0, 164.81,
            123.47, 174.61, 123.47, 174.61, 110.0, 164.81, 123.47, 164.81
        ]

        for i in 0..<Int(frames) {
            let t = Double(i) / 22050.0
            let beatIdx = min(totalBeats - 1, Int(t / beatSec))
            let bt = t - Double(beatIdx) * beatSec
            let mf = melody[beatIdx]
            let bf = bass[beatIdx]
            let mEnv = exp(-bt * 6.5) * min(1.0, bt * 90.0)
            let bEnv = exp(-bt * 5.0) * min(1.0, bt * 80.0)
            let mWave = (sin(2.0 * .pi * mf * bt) + 0.35 * sin(4.0 * .pi * mf * bt)) * mEnv
            let bWave = sin(2.0 * .pi * bf * bt) * bEnv
            ptr[i] = Float(mWave * 0.08 + bWave * 0.07)
        }
        return buf
    }

    private func teardownHardwareEngine() {
        if let oldObserver = configChangeObserver {
            NotificationCenter.default.removeObserver(oldObserver)
            configChangeObserver = nil
        }
        for node in playerPool where engine?.isRunning == true {
            node.stop()
        }
        if engine?.isRunning == true {
            bgmNode?.stop()
            engine?.stop()
        }
        playerPool.removeAll()
        bgmNode = nil
        engine = nil
    }

    private func setupHardwareEngine() {
        teardownHardwareEngine()
        let eng = AVAudioEngine()
        let hwFormat = eng.outputNode.outputFormat(forBus: 0)
        guard hwFormat.channelCount > 0, hwFormat.sampleRate > 0 else {
            return
        }

        for _ in 0..<8 {
            let node = AVAudioPlayerNode()
            eng.attach(node)
            eng.connect(node, to: eng.mainMixerNode, format: format)
            playerPool.append(node)
        }
        let bgm = AVAudioPlayerNode()
        eng.attach(bgm)
        eng.connect(bgm, to: eng.mainMixerNode, format: format)
        eng.connect(eng.mainMixerNode, to: eng.outputNode, format: nil)
        self.bgmNode = bgm
        eng.mainMixerNode.outputVolume = isMuted ? 0.0 : 0.72

        do {
            try eng.start()
            guard eng.isRunning else {
                teardownHardwareEngine()
                return
            }
            self.engine = eng
            configChangeObserver = NotificationCenter.default.addObserver(
                forName: .AVAudioEngineConfigurationChange,
                object: eng,
                queue: .main
            ) { [weak self] _ in
                guard let self, !self.isHeadlessTest else { return }
                self.handleConfigurationChange()
            }
            if !isMuted, let loop = buffers["lawn_bgm_loop"] {
                bgm.stop()
                bgm.scheduleBuffer(loop, at: nil, options: [.loops, .interrupts])
                bgm.play()
            }
        } catch {
            teardownHardwareEngine()
        }
    }

    private func handleConfigurationChange() {
        guard !isMuted else { return }
        resumeEngineAndBGMIfNeeded(forceReconnectAndReschedule: true)
    }

    private func resumeEngineAndBGMIfNeeded(forceReconnectAndReschedule: Bool = false) {
        guard let eng = engine else {
            setupHardwareEngine()
            return
        }
        let hwFormat = eng.outputNode.outputFormat(forBus: 0)
        guard hwFormat.channelCount > 0, hwFormat.sampleRate > 0 else { return }

        let needsRestart = !eng.isRunning || forceReconnectAndReschedule
        if needsRestart {
            if forceReconnectAndReschedule {
                eng.stop()
                eng.connect(eng.mainMixerNode, to: eng.outputNode, format: nil)
                eng.mainMixerNode.outputVolume = isMuted ? 0.0 : 0.72
            }
            if !eng.isRunning {
                do {
                    try eng.start()
                } catch {
                    setupHardwareEngine()
                    return
                }
            }
        }

        guard let activeEng = engine, activeEng.isRunning else { return }
        if !isMuted, let bgm = bgmNode, let loop = buffers["lawn_bgm_loop"] {
            if needsRestart || !bgm.isPlaying {
                bgm.stop()
                bgm.scheduleBuffer(loop, at: nil, options: [.loops, .interrupts])
                bgm.play()
            }
        }
    }

    public func toggleMute() {
        guard !isHeadlessTest else { return }
        isMuted.toggle()
        if !isMuted {
            if engine == nil {
                setupHardwareEngine()
            } else {
                resumeEngineAndBGMIfNeeded(forceReconnectAndReschedule: !(engine?.isRunning ?? false))
            }
        }
        engine?.mainMixerNode.outputVolume = isMuted ? 0.0 : 0.72
    }

    public func play(_ cue: AudioCue) {
        guard !isMuted, !isHeadlessTest else { return }
        if engine == nil || engine?.isRunning == false {
            resumeEngineAndBGMIfNeeded(forceReconnectAndReschedule: true)
        }
        guard let activeEng = engine, activeEng.isRunning, !playerPool.isEmpty else { return }
        let key: String
        switch cue {
        case .plant: key = "plant1"
        case .fusionEmerald: key = "fusion_emerald"
        case .fusionUltimate: key = "fusion_ultimate"
        case .collectSun: key = "points"
        case .collectCoin: key = "chime"
        case .cherryExplosion: key = "cherrybomb"
        case .doomExplosion: key = "doomshroom"
        case .jalapenoFire: key = "jalapeno"
        case .freeze: key = "frozen"
        case .chomp: key = "chomp"
        case .splat: key = "splat"
        case .shieldHit: key = "shieldhit"
        case .cobLaunch: key = "coblaunch"
        case .hypnosis: key = "mindcontrolled"
        case .waveSiren: key = "awooga"
        case .win: key = "winmusic"
        case .lose: key = "losemusic"
        case .buttonClick: key = "buttonclick"
        case .buzzer: key = "buzzer"
        }

        guard let buf = buffers[key] ?? buffers["fusion_emerald"] else { return }
        let node = playerPool[nextPoolIndex % playerPool.count]
        nextPoolIndex &+= 1
        node.stop()
        node.scheduleBuffer(buf, at: nil, options: [])
        node.play()
    }

    public func runDiagnostics() -> AudioDiagnosticsReport {
        var peakOK = true
        for (_, buf) in buffers {
            if let ch = buf.floatChannelData?[0] {
                for i in 0..<Int(buf.frameLength) {
                    if abs(ch[i]) > 1.05 || ch[i].isNaN {
                        peakOK = false
                        break
                    }
                }
            }
        }
        let popCapCount = buffers.keys.filter { !["fusion_emerald", "fusion_ultimate", "lawn_bgm_loop"].contains($0) }.count
        return AudioDiagnosticsReport(
            loadedPopCapEffectsCount: popCapCount,
            proceduralFusionBuffersReady: buffers["fusion_emerald"] != nil && buffers["fusion_ultimate"] != nil && buffers["lawn_bgm_loop"] != nil,
            isMutedForHeadlessOrTest: isMuted,
            peakAmplitudeWithinBounds: peakOK
        )
    }
}
