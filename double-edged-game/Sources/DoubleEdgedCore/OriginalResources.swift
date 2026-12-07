import CryptoKit
import Foundation

public struct OriginalPlayerIntegrityReport: Codable, Equatable, Sendable {
    public let playerRootPath: String
    public let swfPath: String
    public let swfSizeBytes: Int
    public let swfSHA256: String
    public let expectedSWFSHA256: String
    public let swfHashMatches: Bool
    public let ruffleJSExists: Bool
    public let wasmFilesCount: Int
    public let capturedFramesCount: Int

    public var isHealthy: Bool {
        swfHashMatches && ruffleJSExists && wasmFilesCount >= 2
    }
}

public enum OriginalResources {
    public static let requiredPlayerFiles: [String] = [
        "index.html",
        "host.js",
        "gamepad.js",
        "audio-bridge.js",
        "original.swf",
        "player/ruffle.js"
    ]

    public static func locatePlayerRoot(
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> URL? {
        var candidates: [URL] = []

        if let overrideRepo = environment["DOUBLE_EDGED_REPO_ROOT"], !overrideRepo.isEmpty {
            candidates.append(URL(fileURLWithPath: overrideRepo, isDirectory: true).appendingPathComponent("OriginalPlayer", isDirectory: true))
        }
        if let overridePlayer = environment["DOUBLE_EDGED_PLAYER_ROOT"], !overridePlayer.isEmpty {
            candidates.append(URL(fileURLWithPath: overridePlayer, isDirectory: true))
        }
        if let mainRes = Bundle.main.resourceURL {
            candidates.append(mainRes.appendingPathComponent("OriginalPlayer", isDirectory: true))
        }

        // Source-tree relative fallback during local swift test / swift run
        let sourceRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        candidates.append(sourceRoot.appendingPathComponent("OriginalPlayer", isDirectory: true))

        // Installed app bundle fallback when ~/.local/bin/double-edged runs after .build cleanup
        candidates.append(URL(fileURLWithPath: "/Applications/Double Edged.app/Contents/Resources/OriginalPlayer", isDirectory: true))

        let fm = FileManager.default
        for root in candidates {
            let swf = root.appendingPathComponent("original.swf")
            let ruffle = root.appendingPathComponent("player/ruffle.js")
            if fm.fileExists(atPath: swf.path) && fm.fileExists(atPath: ruffle.path) {
                return root.standardizedFileURL
            }
        }
        return nil
    }

    public static func locateRepositoryRoot(
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> URL? {
        if let overrideRepo = environment["DOUBLE_EDGED_REPO_ROOT"], !overrideRepo.isEmpty {
            let url = URL(fileURLWithPath: overrideRepo, isDirectory: true)
            if FileManager.default.fileExists(atPath: url.appendingPathComponent("Package.swift").path) {
                return url.standardizedFileURL
            }
        }
        let sourceRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        if FileManager.default.fileExists(atPath: sourceRoot.appendingPathComponent("Package.swift").path) {
            return sourceRoot.standardizedFileURL
        }
        return nil
    }

    public static func sha256Hex(of fileURL: URL) throws -> String {
        let data = try Data(contentsOf: fileURL, options: .mappedIfSafe)
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    public static func verifyIntegrity() throws -> OriginalPlayerIntegrityReport {
        guard let root = locatePlayerRoot() else {
            throw NSError(
                domain: "DoubleEdgedResources",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "OriginalPlayer directory not found in bundle, repo, or /Applications/Double Edged.app"]
            )
        }
        let fm = FileManager.default
        for rel in requiredPlayerFiles {
            let path = root.appendingPathComponent(rel).path
            if !fm.fileExists(atPath: path) {
                throw NSError(
                    domain: "DoubleEdgedResources",
                    code: 2,
                    userInfo: [NSLocalizedDescriptionKey: "Missing required OriginalPlayer file: \(rel)"]
                )
            }
        }
        let swfURL = root.appendingPathComponent("original.swf")
        let attrs = try fm.attributesOfItem(atPath: swfURL.path)
        let size = (attrs[.size] as? NSNumber)?.intValue ?? 0
        let digest = try sha256Hex(of: swfURL)

        let playerSubdir = root.appendingPathComponent("player", isDirectory: true)
        let playerItems = (try? fm.contentsOfDirectory(atPath: playerSubdir.path)) ?? []
        let wasmCount = playerItems.filter { $0.hasSuffix(".wasm") }.count

        let framesDir = root.appendingPathComponent("frames", isDirectory: true)
        let frameItems = (try? fm.contentsOfDirectory(atPath: framesDir.path)) ?? []
        let pngCount = frameItems.filter { $0.hasSuffix(".png") }.count

        return OriginalPlayerIntegrityReport(
            playerRootPath: root.path,
            swfPath: swfURL.path,
            swfSizeBytes: size,
            swfSHA256: digest,
            expectedSWFSHA256: DoubleEdgedMetadata.controllableSWFSHA256,
            swfHashMatches: digest == DoubleEdgedMetadata.controllableSWFSHA256,
            ruffleJSExists: fm.fileExists(atPath: root.appendingPathComponent("player/ruffle.js").path),
            wasmFilesCount: wasmCount,
            capturedFramesCount: pngCount
        )
    }
}
