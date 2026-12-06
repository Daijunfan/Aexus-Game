import AppKit
import CoreGraphics
import Foundation
import ImageIO
import FusionCore

public final class FusionMediaStore: @unchecked Sendable {
    public static let shared = FusionMediaStore()

    public let mediaRootURL: URL?
    private var imageCache: [String: NSImage] = [:]
    private let lock = NSLock()

    public init() {
        var candidates: [URL] = []
        if let envDir = ProcessInfo.processInfo.environment["PVZ_FUSION_MEDIA_DIR"] {
            candidates.append(URL(fileURLWithPath: envDir, isDirectory: true))
        }
        if let mainRes = Bundle.main.resourceURL {
            candidates.append(mainRes.appendingPathComponent("FusionMedia", isDirectory: true))
        }
        let execURL = URL(fileURLWithPath: CommandLine.arguments.first ?? ".").resolvingSymlinksInPath()
        let appRes = execURL.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Resources/FusionMedia", isDirectory: true)
        candidates.append(appRes)
        candidates.append(URL(fileURLWithPath: "/Applications/PvZ Fusion.app/Contents/Resources/FusionMedia", isDirectory: true))
        candidates.append(URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Applications/PvZ Fusion.app/Contents/Resources/FusionMedia", isDirectory: true))
        candidates.append(URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Sources/FusionAssets/Resources/FusionMedia", isDirectory: true))
        candidates.append(URL(fileURLWithPath: "/Users/djf/develop/CS/old-games/pvz-fusion/Sources/FusionAssets/Resources/FusionMedia", isDirectory: true))

        self.mediaRootURL = candidates.first(where: { FileManager.default.fileExists(atPath: $0.appendingPathComponent("plants/peashooter.png").path) })
    }

    public func image(relativePath: String) -> NSImage? {
        lock.lock()
        if let cached = imageCache[relativePath] {
            lock.unlock()
            return cached
        }
        lock.unlock()

        guard let root = mediaRootURL else { return nil }
        let url = root.appendingPathComponent(relativePath)
        guard FileManager.default.fileExists(atPath: url.path),
              let img = NSImage(contentsOf: url) else {
            return nil
        }

        lock.lock()
        imageCache[relativePath] = img
        lock.unlock()
        return img
    }

    public func plantImage(id: String, alternatePose: Bool = false) -> NSImage? {
        if alternatePose, let alt = image(relativePath: "plants/\(id)_2.png") {
            return alt
        }
        return image(relativePath: "plants/\(id).png") ?? image(relativePath: "plants/peashooter.png")
    }

    public func zombieImage(id: String, alternatePose: Bool = false) -> NSImage? {
        if alternatePose, let alt = image(relativePath: "zombies/\(id)_2.png") {
            return alt
        }
        return image(relativePath: "zombies/\(id).png") ?? image(relativePath: "zombies/normal_zombie.png")
    }

    public func backgroundImage(for scene: SceneType) -> NSImage? {
        switch scene {
        case .dayGrass5x9: return image(relativePath: "ui/bg_day.jpg")
        case .nightGrave5x9: return image(relativePath: "ui/bg_night.jpg")
        case .poolYard6x9: return image(relativePath: "ui/bg_pool.jpg")
        case .fogPool6x9: return image(relativePath: "ui/bg_fog.jpg")
        case .roofSlope5x9: return image(relativePath: "ui/bg_roof.jpg")
        }
    }

    public func uiImage(_ name: String) -> NSImage? {
        image(relativePath: "ui/\(name)")
    }

    public func audioURL(_ stem: String) -> URL? {
        guard let root = mediaRootURL else { return nil }
        for ext in ["wav", "m4a", "caf"] {
            let url = root.appendingPathComponent("audio/\(stem).\(ext)")
            if FileManager.default.fileExists(atPath: url.path) {
                return url
            }
        }
        return nil
    }

    public static func savePNG(_ rep: NSBitmapImageRep, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard let data = rep.representation(using: .png, properties: [:]) else {
            throw NSError(domain: "FusionAssets", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to encode PNG"])
        }
        try data.write(to: url, options: .atomic)
    }

    /// Renders the 1024px Flaming Cherry-Pea Fusion Native macOS AppIcon directly via CoreGraphics + bundled PopCap Fusion sprites
    public func renderAppIcon(size: Int = 1024) -> NSBitmapImageRep? {
        // Prefer master pre-supersampled icon_1024.png if present in app Resources or repo assets, else synthesize from FusionMedia
        let candidateMasterPaths: [URL] = [
            Bundle.main.resourceURL?.appendingPathComponent("icon_1024.png"),
            mediaRootURL?.appendingPathComponent("ui/icon_1024.png"),
            URL(fileURLWithPath: "/Applications/PvZ Fusion.app/Contents/Resources/icon_1024.png"),
            URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("assets/icon_1024.png"),
            URL(fileURLWithPath: "/Users/djf/develop/CS/old-games/pvz-fusion/assets/icon_1024.png")
        ].compactMap { $0 }

        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: size,
            pixelsHigh: size,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else { return nil }
        rep.size = NSSize(width: size, height: size)

        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
        NSGraphicsContext.current = ctx
        ctx.imageInterpolation = .high

        if let masterURL = candidateMasterPaths.first(where: { FileManager.default.fileExists(atPath: $0.path) }),
           let masterImg = NSImage(contentsOf: masterURL) {
            masterImg.draw(in: NSRect(x: 0, y: 0, width: size, height: size))
            return rep
        }

        // Standalone fallback compositor from bundled FusionMedia sprites
        let cg = ctx.cgContext
        let s = CGFloat(size)
        let inset = s * (100.0 / 1024.0)
        let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
        let radius = rect.width * 0.225
        let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)

        cg.saveGState()
        cg.setShadow(offset: CGSize(width: 0, height: -s * 0.016), blur: s * 0.025, color: NSColor(calibratedWhite: 0, alpha: 0.45).cgColor)
        cg.addPath(path)
        cg.setFillColor(NSColor(calibratedRed: 0.16, green: 0.38, blue: 0.14, alpha: 1.0).cgColor)
        cg.fillPath()
        cg.restoreGState()

        cg.saveGState()
        cg.addPath(path)
        cg.clip()

        if let bg = backgroundImage(for: .dayGrass5x9) {
            bg.draw(in: rect)
        }
        // Golden-emerald fusion rune ellipse
        NSColor(calibratedRed: 0.25, green: 0.98, blue: 0.48, alpha: 0.35).setFill()
        NSBezierPath(ovalIn: NSRect(x: s * 0.16, y: s * 0.16, width: s * 0.56, height: s * 0.18)).fill()
        NSColor(calibratedRed: 1.0, green: 0.84, blue: 0.25, alpha: 0.90).setStroke()
        let ring = NSBezierPath(ovalIn: NSRect(x: s * 0.18, y: s * 0.17, width: s * 0.52, height: s * 0.15))
        ring.lineWidth = s * 0.008
        ring.stroke()

        if let hero = plantImage(id: "ultimate_cherry_gatling") {
            hero.draw(in: NSRect(x: s * 0.12, y: s * 0.19, width: s * 0.58, height: s * 0.58))
        }
        if let fire = uiImage("proj_firepea.png") {
            fire.draw(in: NSRect(x: s * 0.58, y: s * 0.44, width: s * 0.26, height: s * 0.20))
        }
        cg.restoreGState()

        cg.addPath(path)
        cg.setStrokeColor(NSColor(calibratedRed: 1.0, green: 0.90, blue: 0.55, alpha: 0.65).cgColor)
        cg.setLineWidth(s * 0.006)
        cg.strokePath()

        return rep
    }
}
