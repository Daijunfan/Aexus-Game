import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

enum EditionCapture {
    static func export(from source: URL, to output: URL, scale: Double?) throws {
        let data = try Data(contentsOf: source)
        let options = [kCGImageSourceShouldCacheImmediately: true] as CFDictionary
        guard let png = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetType(png) as String? == UTType.png.identifier,
              CGImageSourceGetCount(png) == 1,
              let image = CGImageSourceCreateImageAtIndex(png, 0, options),
              CGImageSourceGetStatusAtIndex(png, 0) == .statusComplete else {
            throw error("Expected a complete, single-frame PNG capture at \(source.path)")
        }

        let factor = scale ?? 1
        let width = (Double(image.width) * factor).rounded()
        let height = (Double(image.height) * factor).rounded()
        guard factor.isFinite, factor > 0,
              (1...8192).contains(width), (1...8192).contains(height) else {
            throw error("Invalid capture scale \(factor). Each output dimension must be 1...8192 pixels.")
        }

        let result: Data
        if Int(width) == image.width && Int(height) == image.height {
            result = data
        } else {
            result = try resizedPNG(image, width: Int(width), height: Int(height))
        }

        try FileManager.default.createDirectory(at: output.deletingLastPathComponent(), withIntermediateDirectories: true)
        try result.write(to: output, options: .atomic)
    }

    private static func resizedPNG(_ image: CGImage, width: Int, height: Int) throws -> Data {
        let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: width * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw error("Could not allocate a \(width) × \(height) capture.")
        }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        guard let rendered = context.makeImage(),
              let bytes = CFDataCreateMutable(nil, 0),
              let destination = CGImageDestinationCreateWithData(bytes, UTType.png.identifier as CFString, 1, nil) else {
            throw error("Could not create the PNG destination.")
        }
        CGImageDestinationAddImage(destination, rendered, nil)
        guard CGImageDestinationFinalize(destination) else { throw error("PNG encoding failed.") }
        return bytes as Data
    }

    private static func error(_ message: String) -> NSError {
        NSError(domain: "HoboCLI.EditionCapture", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
    }
}
