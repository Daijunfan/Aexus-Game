import AVFoundation
import Foundation
import WebKit

/// Receives the stereo PCM mix from bundled Flash SWF movies via Ruffle's audio bridge.
@MainActor
final class MarioAudioBridge: NSObject, WKScriptMessageHandlerWithReply {
    private static let frames: AVAudioFrameCount = 1024
    private static let bytesPerPlane = Int(frames) * MemoryLayout<Float>.stride

    private weak var messageController: WKUserContentController?
    private var isClosing = false
    private var isClosed = false
    private var engine: AVAudioEngine?
    private var player: AVAudioPlayerNode?
    private var queued = 0
    private var generation = 0

    static func install(in configuration: WKWebViewConfiguration, resources: URL, silent: Bool) -> MarioAudioBridge? {
        let controller = configuration.userContentController
        guard let source = try? String(
            contentsOf: resources.appendingPathComponent("audio-bridge.js"),
            encoding: .utf8
        ) else {
            return nil
        }
        let prefix = silent ? "window.marioSilent = true;\n" : ""
        controller.addUserScript(WKUserScript(
            source: prefix + source,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true
        ))
        guard !silent else { return nil }
        let bridge = MarioAudioBridge()
        bridge.messageController = controller
        controller.addScriptMessageHandler(bridge, contentWorld: .page, name: "marioAudio")
        return bridge
    }

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage,
        replyHandler: @escaping @MainActor (Any?, String?) -> Void
    ) {
        guard !isClosed,
              message.frameInfo.isMainFrame,
              let url = message.frameInfo.request.url,
              url.scheme == "mario-local", url.host == "game",
              let body = message.body as? [String: Any] else {
            replyHandler(false, nil)
            return
        }
        if isClosing {
            replyHandler(true, nil)
            return
        }
        if body["stop"] as? Bool == true {
            stop()
            replyHandler(true, nil)
            return
        }
        guard let rate = body["rate"] as? Double, (8_000...192_000).contains(rate),
              let pcm = body["pcm"] as? String,
              pcm.utf8.count == ((2 * Self.bytesPerPlane + 2) / 3) * 4,
              let data = Data(base64Encoded: pcm),
              let buffer = Self.decode(data, rate: rate) else {
            replyHandler(false, nil)
            return
        }

        do {
            if player == nil || player?.outputFormat(forBus: 0).sampleRate != rate || engine?.isRunning != true {
                stop()
                let engine = AVAudioEngine()
                let player = AVAudioPlayerNode()
                engine.attach(player)
                engine.connect(player, to: engine.mainMixerNode, format: buffer.format)
                try engine.start()
                self.player = player
                self.engine = engine
            }
            if let player, queued < 4 {
                let currentGeneration = generation
                queued += 1
                player.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) { @Sendable [weak self] _ in
                    Task { @MainActor [weak self] in
                        guard let self, self.generation == currentGeneration else { return }
                        self.queued -= 1
                    }
                }
                if !player.isPlaying { player.play() }
            }
            replyHandler(true, nil)
        } catch {
            stop()
            replyHandler(false, nil)
        }
    }

    func stop() {
        generation &+= 1
        player?.stop()
        engine?.stop()
        player = nil
        engine = nil
        queued = 0
    }

    func beginShutdown() {
        guard !isClosed, !isClosing else { return }
        isClosing = true
        stop()
    }

    func finishShutdown() {
        guard !isClosed else { return }
        isClosing = true
        isClosed = true
        stop()
        messageController?.removeScriptMessageHandler(forName: "marioAudio", contentWorld: .page)
        messageController = nil
    }

    private static func decode(_ data: Data, rate: Double) -> AVAudioPCMBuffer? {
        guard data.count == 2 * bytesPerPlane,
              let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let planes = buffer.floatChannelData else { return nil }
        buffer.frameLength = frames
        for channel in 0..<2 {
            let offset = channel * bytesPerPlane
            data.copyBytes(
                to: UnsafeMutableRawBufferPointer(start: planes[channel], count: bytesPerPlane),
                from: offset..<(offset + bytesPerPlane)
            )
        }
        return buffer
    }

    /// Exercises PCM decoding and native stereo mixing completely offline without touching hardware output.
    static func verifyOffline() throws -> Bool {
        let wave = (0..<Int(frames)).map { sinf(2 * .pi * Float($0) / 64) * 0.25 }
        let planar = wave + wave.map { -$0 * 0.5 }
        let data = planar.withUnsafeBufferPointer { Data(buffer: $0) }
        guard let input = decode(data, rate: 48_000),
              let output = AVAudioPCMBuffer(pcmFormat: input.format, frameCapacity: frames) else {
            return false
        }

        let engine = AVAudioEngine()
        let player = AVAudioPlayerNode()
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: input.format)
        try engine.enableManualRenderingMode(.offline, format: input.format, maximumFrameCount: frames)
        defer {
            player.stop()
            engine.stop()
        }
        player.scheduleBuffer(input)
        try engine.start()
        player.play()

        for _ in 0..<4 {
            let status = try engine.renderOffline(frames, to: output)
            guard status == .success, let planes = output.floatChannelData else { continue }
            for index in 0..<Int(output.frameLength) where abs(planes[0][index]) > 0.1 {
                return abs(planes[1][index] + 0.5 * planes[0][index]) < 0.001
            }
        }
        return false
    }
}
