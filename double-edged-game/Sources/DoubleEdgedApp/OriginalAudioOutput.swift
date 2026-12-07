import AVFoundation
import Foundation
import WebKit

final class OriginalAudioEngine: @unchecked Sendable {
    private let queue = DispatchQueue(label: "com.oldgames.doubleedged.original-audio")
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let silent: Bool
    private var format: AVAudioFormat?
    private var started = false
    private var muted = false

    init(silent: Bool) {
        self.silent = silent
        self.muted = silent
    }

    func setMuted(_ value: Bool) {
        queue.async { [weak self] in
            guard let self else { return }
            self.muted = value || self.silent
            self.player.volume = self.muted ? 0 : 1
            if self.muted && self.started {
                self.player.stop()
                self.player.play()
            }
        }
    }

    func enqueuePlanarFloat32(base64: String, sampleRate: Double) -> Bool {
        if silent { return true }
        guard sampleRate >= 8_000, sampleRate <= 192_000,
              let data = Data(base64Encoded: base64) else {
            return false
        }
        let scalarCount = data.count / MemoryLayout<Float>.size
        guard scalarCount >= 2, scalarCount.isMultiple(of: 2) else { return false }
        let frameCount = AVAudioFrameCount(scalarCount / 2)

        return queue.sync {
            if muted { return true }
            guard ensureGraph(sampleRate: sampleRate),
                  let format,
                  let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
                  let channels = buffer.floatChannelData else {
                return false
            }
            buffer.frameLength = frameCount
            let halfBytes = Int(frameCount) * MemoryLayout<Float>.size
            data.withUnsafeBytes { raw in
                guard let base = raw.baseAddress else { return }
                memcpy(channels[0], base, halfBytes)
                memcpy(channels[1], base.advanced(by: halfBytes), halfBytes)
            }
            if !player.isPlaying { player.play() }
            player.scheduleBuffer(buffer, completionHandler: nil)
            return true
        }
    }

    func stop() {
        queue.sync {
            guard started else { return }
            player.stop()
            engine.stop()
            started = false
        }
    }

    private func ensureGraph(sampleRate: Double) -> Bool {
        if silent { return true }
        if started, let format, abs(format.sampleRate - sampleRate) < 1 {
            if !engine.isRunning {
                do { try engine.start() } catch { started = false }
            }
            if started { return true }
        }
        if started {
            player.stop()
            engine.stop()
            engine.detach(player)
            started = false
        }
        guard let nextFormat = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2) else {
            return false
        }
        if player.engine == nil {
            engine.attach(player)
        }
        engine.connect(player, to: engine.mainMixerNode, format: nextFormat)
        player.volume = muted ? 0 : 1
        do {
            try engine.start()
            player.play()
            format = nextFormat
            started = true
            return true
        } catch {
            return false
        }
    }
}

@MainActor
final class OriginalAudioBridge: NSObject, WKScriptMessageHandlerWithReply {
    private let output: OriginalAudioEngine

    init(silent: Bool) {
        self.output = OriginalAudioEngine(silent: silent)
    }

    func setMuted(_ muted: Bool) {
        output.setMuted(muted)
    }

    func stop() {
        output.stop()
    }

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage,
        replyHandler: @escaping @MainActor @Sendable (Any?, String?) -> Void
    ) {
        guard let payload = message.body as? [String: Any] else {
            replyHandler(false, nil)
            return
        }
        if payload["stop"] as? Bool == true {
            output.stop()
            replyHandler(true, nil)
            return
        }
        guard let pcm = payload["pcm"] as? String,
              let rate = (payload["rate"] as? NSNumber)?.doubleValue else {
            replyHandler(false, nil)
            return
        }
        replyHandler(output.enqueuePlanarFloat32(base64: pcm, sampleRate: rate), nil)
    }
}
