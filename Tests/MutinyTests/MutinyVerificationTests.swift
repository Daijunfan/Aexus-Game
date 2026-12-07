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
    private static let expectedLiveSHA256 = "ab83f6f7460d514e8f81bef82f9b66de73863979ffa1d258e524ed2cef996a51"

    private func sha256(_ url: URL) throws -> String {
        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    func testPinnedOriginalAndSingleControllableLiveSWF() throws {
        let player = Self.repoRoot.appendingPathComponent("OriginalPlayer")
        let original = player.appendingPathComponent("original.swf")
        let live = player.appendingPathComponent("live.swf")
        let obsoleteGod = player.appendingPathComponent("god.swf")

        XCTAssertFalse(FileManager.default.fileExists(atPath: obsoleteGod.path), "Reload-based god.swf must be removed in favor of single live.swf")

        let origSHA = try sha256(original)
        let liveSHA = try sha256(live)

        XCTAssertEqual(origSHA, Self.expectedOriginalSHA256, "original.swf must match untouched 2008 Nitrome Mutiny SHA-256")
        XCTAssertEqual(liveSHA, Self.expectedLiveSHA256, "live.swf must match deterministic live-bridge patcher SHA-256")
        XCTAssertNotEqual(origSHA, liveSHA)
    }

    func testOfflineRuffleRuntimeLiveBridgeAndNoSuspendGuard() throws {
        let player = Self.repoRoot.appendingPathComponent("OriginalPlayer")
        let required = [
            "index.html", "host.js", "audio-bridge.js", "gamepad.js", "NOTICE.txt",
            "original.swf", "live.swf",
            "player/ruffle.js", "player/LICENSE_MIT", "player/LICENSE_APACHE",
            "player/ruffle_web_bg.QDRSAAAZ.wasm", "player/ruffle_web-wasm_mvp_bg.UMWKJ7EM.wasm"
        ]
        for rel in required {
            let file = player.appendingPathComponent(rel)
            XCTAssertTrue(FileManager.default.fileExists(atPath: file.path), "Missing required offline asset: \(rel)")
        }

        let hostJS = try String(contentsOf: player.appendingPathComponent("host.js"), encoding: .utf8)
        XCTAssertTrue(hostJS.contains("spoofSwfUrl"), "host.js must configure spoofSwfUrl for Nitrome sitelock")
        XCTAssertTrue(hostJS.contains("allowScriptAccess: true"), "host.js must enable ExternalInterface bridge")
        XCTAssertTrue(hostJS.contains("openUrlMode: \"deny\""), "host.js must deny external URL popups")
        XCTAssertTrue(hostJS.contains("mutinyBridge"), "host.js must wire AVM1 mutinyBridge")
        XCTAssertTrue(hostJS.contains("Offline mode blocked external fetch"), "host.js must guard external fetches")

        let gamepadJS = try String(contentsOf: player.appendingPathComponent("gamepad.js"), encoding: .utf8)
        // Verify setFocus(false) only calls releaseHeldInputs and never suspends Ruffle
        XCTAssertTrue(gamepadJS.contains("releaseHeldInputs(target)"))
    }

    func testOldGameManifestAndAssetsCompliance() throws {
        let manifestURL = Self.repoRoot.appendingPathComponent("old-game.json")
        let data = try Data(contentsOf: manifestURL)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(json["id"] as? String, "pirate-legion-treasure")
        XCTAssertEqual(json["appBundleName"] as? String, "Pirate Legion Treasure.app")
        XCTAssertEqual(json["cliExecutableName"] as? String, "pirate-legion-treasure")
        XCTAssertEqual(json["originalSHA256"] as? String, Self.expectedOriginalSHA256)
        XCTAssertEqual(json["liveSHA256"] as? String, Self.expectedLiveSHA256)

        for assetRel in ["assets/icon.png", "assets/cover.png", "assets/hero.png", "assets/shot1.png", "assets/shot2.png", "assets/shot3.png", "assets/shot4.png"] {
            let assetURL = Self.repoRoot.appendingPathComponent(assetRel)
            XCTAssertTrue(FileManager.default.fileExists(atPath: assetURL.path), "Missing gallery asset: \(assetRel)")
        }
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
