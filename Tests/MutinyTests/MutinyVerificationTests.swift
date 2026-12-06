import AVFoundation
import CryptoKit
import Foundation
import XCTest

final class MutinyVerificationTests: XCTestCase {
    private static let repoRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()

    private static let expectedOriginalSHA256 = "85e108e8bd5b14edc46963fc733f4f8f6175c9f9bd9ee70bd28dfc74fd8b3ba1"
    private static let expectedGodSHA256 = "c2da90fff761f7b4f75a32cdc03f502bbe743b91bf65bd3b9bc9e2a942d8d70b"

    private func sha256(_ url: URL) throws -> String {
        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    func testPinnedSWFHashesAndDistinctVariants() throws {
        let player = Self.repoRoot.appendingPathComponent("OriginalPlayer")
        let original = player.appendingPathComponent("original.swf")
        let god = player.appendingPathComponent("god.swf")

        let origSHA = try sha256(original)
        let godSHA = try sha256(god)

        XCTAssertEqual(origSHA, Self.expectedOriginalSHA256, "original.swf must match authentic 2008 Nitrome Mutiny SHA-256")
        XCTAssertEqual(godSHA, Self.expectedGodSHA256, "god.swf must match deterministic patcher output SHA-256")
        XCTAssertNotEqual(origSHA, godSHA, "original.swf and god.swf must be distinct")
    }

    func testOfflineRuffleRuntimeAndHostGuardsPresent() throws {
        let player = Self.repoRoot.appendingPathComponent("OriginalPlayer")
        let required = [
            "index.html", "host.js", "audio-bridge.js", "gamepad.js", "NOTICE.txt",
            "player/ruffle.js", "player/LICENSE_MIT", "player/LICENSE_APACHE",
            "player/ruffle_web_bg.QDRSAAAZ.wasm", "player/ruffle_web-wasm_mvp_bg.UMWKJ7EM.wasm"
        ]
        for rel in required {
            let file = player.appendingPathComponent(rel)
            XCTAssertTrue(FileManager.default.fileExists(atPath: file.path), "Missing required offline asset: \(rel)")
        }

        let hostJS = try String(contentsOf: player.appendingPathComponent("host.js"), encoding: .utf8)
        XCTAssertTrue(hostJS.contains("spoofSwfUrl"), "host.js must configure spoofSwfUrl for Nitrome sitelock")
        XCTAssertTrue(hostJS.contains("allowNetworking: \"none\""), "host.js must disable Flash networking")
        XCTAssertTrue(hostJS.contains("openUrlMode: \"deny\""), "host.js must deny external URL popups")
    }

    func testOldGameManifestCompliance() throws {
        let manifestURL = Self.repoRoot.appendingPathComponent("old-game.json")
        let data = try Data(contentsOf: manifestURL)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(json["id"] as? String, "pirate-legion-treasure")
        XCTAssertEqual(json["appBundleName"] as? String, "Pirate Legion Treasure.app")
        XCTAssertEqual(json["cliExecutableName"] as? String, "pirate-legion-treasure")
        XCTAssertEqual(json["originalSHA256"] as? String, Self.expectedOriginalSHA256)
        XCTAssertEqual(json["godSHA256"] as? String, Self.expectedGodSHA256)
    }

    func testOfflineAVAudioEngineStereoRender() throws {
        let frames: AVAudioFrameCount = 1024
        let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 2))
        let input = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames))
        let output = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames))
        let inPlanes = try XCTUnwrap(input.floatChannelData)
        input.frameLength = frames
        for i in 0..<Int(frames) {
            let s = sinf(2 * .pi * Float(i) / 64) * 0.25
            inPlanes[0][i] = s
            inPlanes[1][i] = -s * 0.5
        }
        let engine = AVAudioEngine()
        let player = AVAudioPlayerNode()
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: frames)
        defer {
            player.stop()
            engine.stop()
        }
        player.scheduleBuffer(input)
        try engine.start()
        player.play()

        var verified = false
        for _ in 0..<4 {
            let status = try engine.renderOffline(frames, to: output)
            if status == .success, let planes = output.floatChannelData {
                for i in 0..<Int(output.frameLength) where abs(planes[0][i]) > 0.1 {
                    XCTAssertLessThan(abs(planes[1][i] + 0.5 * planes[0][i]), 0.001)
                    verified = true
                    break
                }
            }
            if verified { break }
        }
        XCTAssertTrue(verified, "AVAudioEngine offline stereo render must produce non-zero phase-accurate output")
    }
}
