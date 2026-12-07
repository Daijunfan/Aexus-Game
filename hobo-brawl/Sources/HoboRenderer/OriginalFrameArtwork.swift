import CoreGraphics
import CoreText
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
            context.saveGState()
            context.clip(to: [
                CGRect(x: 108, y: 32, width: 564, height: 640),
                CGRect(x: 56, y: 32, width: 616, height: 428)
            ])
            context.draw(face, in: tile)
            context.restoreGState()
            let plate = CGRect(x: 58, y: 70, width: 142, height: 83)
            context.setFillColor(CGColor(red: 0.11, green: 0.075, blue: 0.07, alpha: 1))
            context.addPath(CGPath(roundedRect: plate, cornerWidth: 18, cornerHeight: 18, transform: nil))
            context.fillPath()
            label("I–VII", size: 53, x: 73, y: 88,
                  color: CGColor(red: 1, green: 0.83, blue: 0.46, alpha: 1), in: context)
        }
        try write(png, to: output)
    }

    private static func label(_ text: String, size: CGFloat, x: CGFloat, y: CGFloat,
                              color: CGColor, in context: CGContext, bold: Bool = true) {
        let font = CTFontCreateWithName((bold ? "HelveticaNeue-Bold" : "HelveticaNeue") as CFString, size, nil)
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): color
        ]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
        context.textMatrix = .identity
        context.textPosition = CGPoint(x: x, y: y)
        CTLineDraw(line, context)
    }

    public static func renderAssets(to directory: URL) throws {
        let source = try OriginalResources.directory().appendingPathComponent("editions", isDirectory: true)
        let frames = try (1...7).map { try load("gameplay", in: source.appendingPathComponent("hobo\($0)")) }
        let titles = try (1...7).map { try load("cover", in: source.appendingPathComponent("hobo\($0)")) }
        let cream = CGColor(red: 0.98, green: 0.94, blue: 0.84, alpha: 1)
        let gold = CGColor(red: 1, green: 0.72, blue: 0.28, alpha: 1)
        let charcoal = CGColor(red: 0.095, green: 0.084, blue: 0.094, alpha: 1)
        let cover = try canvas(width: 900, height: 1200) { context in
            context.setFillColor(charcoal)
            context.fill(CGRect(x: 0, y: 0, width: 900, height: 1200))
            // Use the authored portrait, keeping the original menu buttons out of the poster.
            if let portrait = titles[0].image.cropping(to: CGRect(x: 590, y: 45, width: 610, height: 790)) {
                context.draw(portrait, in: CGRect(x: 432, y: 571, width: 468, height: 606))
            }
            label("SEETHINGSWARM", size: 24, x: 34, y: 1132, color: gold, in: context)
            label("HOBO", size: 117, x: 27, y: 960, color: cream, in: context)
            label("BRAWL", size: 111, x: 28, y: 853, color: cream, in: context)
            label("THE COMPLETE SERIES", size: 25, x: 36, y: 746, color: cream, in: context)
            label("2008 — 2012", size: 25, x: 36, y: 696, color: gold, in: context, bold: false)
            for index in 1...6 {
                let column = (index - 1) % 3, row = (index - 1) / 3
                let x = 30 + column * 284, y = 310 - row * 246
                context.draw(frames[index].image, in: CGRect(x: x, y: y, width: 272, height: 204))
                label("HOBO \(index + 1)", size: 16, x: CGFloat(x), y: CGFloat(y - 22), color: cream, in: context)
            }
        }
        let hero = try canvas(width: 1600, height: 680) { context in
            context.setFillColor(charcoal)
            context.fill(CGRect(x: 0, y: 0, width: 1600, height: 680))
            for (index, edition) in [1, 3, 4, 6].enumerated() {
                let x = 702 + index % 2 * 443, y = 352 - index / 2 * 337
                context.draw(frames[edition].image, in: CGRect(x: x, y: y, width: 432, height: 324))
            }
            label("SEETHINGSWARM", size: 26, x: 54, y: 584, color: gold, in: context)
            label("HOBO", size: 138, x: 44, y: 383, color: cream, in: context)
            label("BRAWL", size: 138, x: 44, y: 252, color: cream, in: context)
            label("THE COMPLETE SERIES", size: 36, x: 56, y: 138, color: cream, in: context)
            label("I — VII     /     2008 — 2012", size: 25, x: 56, y: 77, color: gold, in: context, bold: false)
        }
        try write(cover, to: directory.appendingPathComponent("cover.png"))
        try write(hero, to: directory.appendingPathComponent("hero.png"))
        for (index, edition) in [0, 2, 4, 6].enumerated() {
            try write(frames[edition].png, to: directory.appendingPathComponent("shot\(index + 1).png"))
        }
    }
}
