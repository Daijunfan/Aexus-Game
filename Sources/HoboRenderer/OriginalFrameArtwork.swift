import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Exports the captured 600 × 450 Flash stage. Source files are captured at 2×.
public enum OriginalFrameArtwork {
    public static let scenes = [
        "preloader", "title", "difficulty", "intro", "tutorial", "combos", "unlock", "checkpoint",
        "section1", "section2", "section3", "section4", "ending", "superhobo", "gameover"
    ]

    private struct Frame {
        let png: Data
        let image: CGImage
    }

    private static func error(_ message: String) -> NSError {
        NSError(domain: "OriginalFrameArtwork", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
    }

    private static func canonicalName(_ name: String) throws -> String {
        switch name {
        case "pause": return "combos"
        case "section1_brawl": return "section1"
        case "section2_park_combo": return "section2"
        case "section3_nightclub": return "section3"
        case "section4_dumptruck": return "section4"
        default:
            guard scenes.contains(name) else { throw error("Unknown original scene '\(name)'.") }
            return name
        }
    }

    private static func load(_ name: String, in directory: URL) throws -> Frame {
        let url = directory.appendingPathComponent(name).appendingPathExtension("png")
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw self.error("Cannot read original frame \(url.path): \(error.localizedDescription)")
        }

        let options = [kCGImageSourceShouldCacheImmediately: true] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetType(source) as String? == UTType.png.identifier,
              CGImageSourceGetCount(source) == 1,
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              properties[kCGImagePropertyPixelWidth] as? Int == 1200,
              properties[kCGImagePropertyPixelHeight] as? Int == 900,
              let image = CGImageSourceCreateImageAtIndex(source, 0, options),
              CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete else {
            throw error("Expected a complete 1200 × 900 original PNG frame at \(url.path).")
        }
        return Frame(png: data, image: image)
    }

    private static func dimensions(scale: Double) throws -> (width: Int, height: Int) {
        let width = (600 * scale).rounded()
        let height = (450 * scale).rounded()
        guard (1...8192).contains(width), (1...8192).contains(height) else {
            throw error("Invalid snapshot scale \(scale). Each output dimension must be 1...8192 pixels.")
        }
        return (Int(width), Int(height))
    }

    private static func canvas(width: Int, height: Int, drawing: (CGContext) -> Void) throws -> Data {
        let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: width * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { throw error("Could not allocate a \(width) × \(height) artwork canvas.") }
        context.interpolationQuality = .high
        drawing(context)
        guard let bytes = CFDataCreateMutable(nil, 0),
              let image = context.makeImage(),
              let destination = CGImageDestinationCreateWithData(bytes, UTType.png.identifier as CFString, 1, nil)
        else { throw error("Could not create the output PNG.") }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw error("PNG encoding failed.") }
        return bytes as Data
    }

    private static func snapshotData(_ frame: Frame, width: Int, height: Int) throws -> Data {
        if width == frame.image.width && height == frame.image.height { return frame.png }
        return try canvas(width: width, height: height) { context in
            context.draw(frame.image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
    }

    private static func write(_ data: Data, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }

    public static func snapshot(scene: String, scale: Double, to output: URL) throws {
        let size = try dimensions(scale: scale)
        let name = try canonicalName(scene)
        let directory = try OriginalResources.directory().appendingPathComponent("frames", isDirectory: true)
        let frame = try load(name, in: directory)
        try write(snapshotData(frame, width: size.width, height: size.height), to: output)
    }

    public static func snapshots(scale: Double, to directory: URL) throws {
        let size = try dimensions(scale: scale)
        let source = try OriginalResources.directory().appendingPathComponent("frames", isDirectory: true)
        // Validate every input before replacing an existing gallery.
        let frames = try scenes.map { try load($0, in: source) }
        for (name, frame) in zip(scenes, frames) {
            let output = directory.appendingPathComponent(name).appendingPathExtension("png")
            try write(snapshotData(frame, width: size.width, height: size.height), to: output)
        }
    }

    public static func renderIcon(size: Int, to output: URL) throws {
        guard (16...1024).contains(size) else { throw error("Icon size must be 16...1024 pixels.") }
        let source = try OriginalResources.directory().appendingPathComponent("frames", isDirectory: true)
        let frame = try load("title", in: source)
        // Source pixels use the title's top-left origin. The hair and beard span y≈72...638.
        let portrait = CGRect(x: 560, y: 18, width: 640, height: 640)
        let backdropPixel = CGRect(x: 1180, y: 300, width: 1, height: 1)
        guard let face = frame.image.cropping(to: portrait),
              let backdrop = frame.image.cropping(to: backdropPixel) else {
            throw error("Player portrait crop failed.")
        }
        let png = try canvas(width: size, height: size) { context in
            let factor = CGFloat(size) / 704
            context.scaleBy(x: factor, y: factor)
            let tile = CGRect(x: 32, y: 32, width: 640, height: 640)
            context.addPath(CGPath(roundedRect: tile, cornerWidth: 116, cornerHeight: 116, transform: nil))
            context.clip()
            context.draw(backdrop, in: tile)

            // Keep the title lettering to the left of the portrait outside the icon.
            // In Quartz's bottom-left coordinates, y=460 corresponds to source y=230.
            context.clip(to: [
                CGRect(x: 108, y: 32, width: 564, height: 640),
                CGRect(x: 56, y: 32, width: 616, height: 428)
            ])
            context.draw(face, in: tile)
        }
        try write(png, to: output)
    }

    public static func renderAssets(to directory: URL) throws {
        let source = try OriginalResources.directory().appendingPathComponent("frames", isDirectory: true)
        let title = try load("title", in: source)
        let shots = try (1...4).map { try load("section\($0)", in: source) }
        guard let first = shots.first, let last = shots.last else { throw error("Missing section captures.") }

        // Two complete 4:3 stage frames, including the HUD, inside each container format.
        let cover = try canvas(width: 900, height: 1200) { context in
            context.setFillColor(gray: 0, alpha: 1)
            context.fill(CGRect(x: 0, y: 0, width: 900, height: 1200))
            context.draw(title.image, in: CGRect(x: 50, y: 600, width: 800, height: 600))
            context.draw(first.image, in: CGRect(x: 50, y: 0, width: 800, height: 600))
        }
        let hero = try canvas(width: 1600, height: 680) { context in
            context.setFillColor(gray: 0, alpha: 1)
            context.fill(CGRect(x: 0, y: 0, width: 1600, height: 680))
            context.draw(title.image, in: CGRect(x: 0, y: 40, width: 800, height: 600))
            context.draw(last.image, in: CGRect(x: 800, y: 40, width: 800, height: 600))
        }
        try write(cover, to: directory.appendingPathComponent("cover.png"))
        try write(hero, to: directory.appendingPathComponent("hero.png"))
        for (index, frame) in shots.enumerated() {
            try write(frame.png, to: directory.appendingPathComponent("shot\(index + 1).png"))
        }
    }
}
