import AppKit
import CoreGraphics
import Darwin
import Foundation
import ImageIO
import FusionCore

// MARK: - Unified Media Atlas Loader (Zero Bundle.module Dependency — Safe After .build Cleanup)

public final class MediaAtlas: @unchecked Sendable {
    public static let shared = MediaAtlas()

    public let mediaRootURL: URL?
    private var imageCache: [String: CGImage] = [:]
    private let lock = NSLock()

    public init() {
        self.mediaRootURL = Self.locateMediaRoot()
    }

    private static func executableResolvedURL() -> URL? {
        var size: UInt32 = 0
        _ = _NSGetExecutablePath(nil, &size)
        guard size > 0 else { return nil }
        var buf = [CChar](repeating: 0, count: Int(size))
        guard _NSGetExecutablePath(&buf, &size) == 0 else { return nil }
        let rawBytes = buf.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
        let path = String(decoding: rawBytes, as: UTF8.self)
        return URL(fileURLWithPath: path).resolvingSymlinksInPath()
    }

    public static func locateMediaRoot() -> URL? {
        let fm = FileManager.default
        let env = ProcessInfo.processInfo.environment
        var candidates: [URL] = []

        for key in ["PVZ_FUSION_MEDIA_DIR", "PVZ_FUSION_MEDIA_ROOT"] {
            if let raw = env[key], !raw.isEmpty {
                candidates.append(URL(fileURLWithPath: raw, isDirectory: true))
            }
        }
        if let resURL = Bundle.main.resourceURL {
            candidates.append(resURL.appendingPathComponent("FusionMedia", isDirectory: true))
        }
        if let exeURL = executableResolvedURL() {
            let macOSDir = exeURL.deletingLastPathComponent()
            let contentsDir = macOSDir.deletingLastPathComponent()
            candidates.append(contentsDir.appendingPathComponent("Resources/FusionMedia", isDirectory: true))
        }
        candidates.append(URL(fileURLWithPath: "/Applications/PvZ Fusion.app/Contents/Resources/FusionMedia", isDirectory: true))
        let userAppMedia = URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
            .appendingPathComponent("Applications/PvZ Fusion.app/Contents/Resources/FusionMedia", isDirectory: true)
        candidates.append(userAppMedia)

        let srcFile = URL(fileURLWithPath: #filePath)
        let moduleDir = srcFile.deletingLastPathComponent()
        candidates.append(moduleDir.appendingPathComponent("Resources/FusionMedia", isDirectory: true))

        for cand in candidates {
            let sentinelPlant = cand.appendingPathComponent("plants/peashooter.png").path
            let sentinelBg = cand.appendingPathComponent("ui/bg_day.jpg").path
            if fm.fileExists(atPath: sentinelPlant) && fm.fileExists(atPath: sentinelBg) {
                return cand
            }
        }
        return nil
    }

    public func cgImage(relativePath: String) -> CGImage? {
        lock.lock()
        if let hit = imageCache[relativePath] {
            lock.unlock()
            return hit
        }
        lock.unlock()

        guard let root = mediaRootURL else { return nil }
        let url = root.appendingPathComponent(relativePath)
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
            return nil
        }

        lock.lock()
        imageCache[relativePath] = img
        lock.unlock()
        return img
    }

    public func plantImage(_ plantId: String, secondaryPose: Bool = false) -> CGImage? {
        if secondaryPose, let p2 = cgImage(relativePath: "plants/\(plantId)_2.png") {
            return p2
        }
        return cgImage(relativePath: "plants/\(plantId).png")
    }

    public func zombieImage(_ zombieId: String, secondaryPose: Bool = false) -> CGImage? {
        if secondaryPose, let z2 = cgImage(relativePath: "zombies/\(zombieId)_2.png") {
            return z2
        }
        return cgImage(relativePath: "zombies/\(zombieId).png")
    }

    public func sceneBackground(_ scene: SceneKind) -> CGImage? {
        switch scene {
        case .day: return cgImage(relativePath: "ui/bg_day.jpg")
        case .night: return cgImage(relativePath: "ui/bg_night.jpg")
        case .pool: return cgImage(relativePath: "ui/bg_pool.jpg")
        case .fog: return cgImage(relativePath: "ui/bg_fog.jpg")
        case .roof: return cgImage(relativePath: "ui/bg_roof.jpg")
        }
    }

    public func uiImage(_ name: String) -> CGImage? {
        cgImage(relativePath: "ui/\(name)")
    }

    public func audioURL(_ soundName: String) -> URL? {
        guard let root = mediaRootURL else { return nil }
        let url = root.appendingPathComponent("audio/\(soundName).m4a")
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    public func allAudioFiles() -> [URL] {
        guard let root = mediaRootURL else { return [] }
        let dir = root.appendingPathComponent("audio", isDirectory: true)
        return ((try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension.lowercased() == "m4a" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }
}
