import AVFoundation
import Foundation

public struct OfflineAudioCheckReport: Codable, Equatable, Sendable {
    public let sampleRate: Double
    public let channels: Int
    public let renderedFrames: Int
    public let peakAmplitude: Float
    public let rmsAmplitude: Float
    public let passed: Bool
}

public enum AudioPipelineVerifier {
    /// Exercises the exact 48 kHz non-interleaved Float32 stereo AVAudioEngine + AVAudioPlayerNode
    /// pipeline used by OriginalAudioOutput strictly in manual offline render mode (zero speaker output).
    public static func runSilentOfflineCheck() throws -> OfflineAudioCheckReport {
        let engine = AVAudioEngine()
        let player = AVAudioPlayerNode()
        guard let format = AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 2) else {
            throw NSError(domain: "DoubleEdgedAudio", code: 1, userInfo: [NSLocalizedDescriptionKey: "Unable to create 48kHz stereo AVAudioFormat"])
        }
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        _ = engine.mainMixerNode // materialize mainMixer -> outputNode connection

        let chunkFrames: AVAudioFrameCount = 256
        let chunkCount = 8
        let totalFrames = chunkFrames * AVAudioFrameCount(chunkCount)
        try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: chunkFrames)
        try engine.start()

        guard let srcBuffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: totalFrames),
              let chans = srcBuffer.floatChannelData else {
            engine.stop()
            throw NSError(domain: "DoubleEdgedAudio", code: 2, userInfo: [NSLocalizedDescriptionKey: "Unable to allocate source PCM buffer"])
        }
        srcBuffer.frameLength = totalFrames
        for i in 0..<Int(totalFrames) {
            let t = Double(i) / 48_000.0
            let env = Float(sin(Double.pi * Double(i) / Double(totalFrames)))
            chans[0][i] = env * Float(0.35 * sin(2.0 * Double.pi * 220.0 * t))
            chans[1][i] = env * Float(0.35 * sin(2.0 * Double.pi * 330.0 * t))
        }
        player.scheduleBuffer(srcBuffer, at: nil, options: [], completionHandler: nil)
        player.play()

        guard let outChunk = AVAudioPCMBuffer(pcmFormat: engine.manualRenderingFormat, frameCapacity: chunkFrames) else {
            engine.stop()
            throw NSError(domain: "DoubleEdgedAudio", code: 3, userInfo: [NSLocalizedDescriptionKey: "Unable to allocate output PCM buffer"])
        }

        var peak: Float = 0
        var sumSq: Double = 0
        var accumulatedFrames = 0

        for _ in 0..<chunkCount {
            let status = try engine.renderOffline(chunkFrames, to: outChunk)
            if status == .success, let outChans = outChunk.floatChannelData {
                let n = Int(outChunk.frameLength)
                accumulatedFrames += n
                for ch in 0..<Int(outChunk.format.channelCount) {
                    for i in 0..<n {
                        let s = abs(outChans[ch][i])
                        if s > peak { peak = s }
                        sumSq += Double(s * s)
                    }
                }
            }
        }

        player.stop()
        engine.stop()

        let rms = Float(sqrt(sumSq / Double(max(1, accumulatedFrames * 2))))
        return OfflineAudioCheckReport(
            sampleRate: format.sampleRate,
            channels: Int(format.channelCount),
            renderedFrames: accumulatedFrames,
            peakAmplitude: peak,
            rmsAmplitude: rms,
            passed: peak > 0.10 && rms > 0.02
        )
    }
}
