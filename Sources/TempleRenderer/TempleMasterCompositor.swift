import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import TempleCore
import TempleLevels

// MANAGER-OWNED COMPOSITOR: TempleMasterCompositor.swift
// Composites Track 3 (TempleSceneRenderer), Track 4 (CharacterAndFXRenderer), Track 5 (TempleUIRenderer),
// and Track 6 (TempleMasterAppIcon) onto 120Hz Metal-backed CGContexts or headless 2x Retina PNG buffers.

public enum TempleMasterCompositor {
    public static func renderFrame(
        in ctx: CGContext,
        canvasSize: CGSize,
        world: TempleWorld?,
        presentation: AppPresentationState
    ) {
        ctx.saveGState()
        let scaleX = canvasSize.width / TempleConstants.logicalWidth
        let scaleY = canvasSize.height / TempleConstants.logicalHeight
        ctx.scaleBy(x: scaleX, y: scaleY)

        switch presentation.screenMode {
        case .title:
            TempleUIRenderer.renderTitleScreen(in: ctx, presentation: presentation)

        case .templeMap:
            TempleUIRenderer.renderTempleMapScreen(in: ctx, presentation: presentation)

        case .playing, .paused, .victory, .gameOver:
            if let world {
                TempleSceneRenderer.renderChamber(
                    in: ctx,
                    world: world,
                    animationTime: presentation.animationTime,
                    alpha: presentation.interpolationAlpha
                )
                CharacterAndFXRenderer.renderEntitiesAndParticles(
                    in: ctx,
                    world: world,
                    animationTime: presentation.animationTime,
                    alpha: presentation.interpolationAlpha,
                    showGhost: presentation.ghostEnabled
                )
                TempleUIRenderer.renderInGameHUDAndOverlays(
                    in: ctx,
                    world: world,
                    presentation: presentation
                )
            } else {
                TempleUIRenderer.renderTitleScreen(in: ctx, presentation: presentation)
            }
        }

        ctx.restoreGState()
    }

    @discardableResult
    public static func exportOffscreenPNG(
        to fileURL: URL,
        pixelWidth: Int = 2560,
        pixelHeight: Int = 1800,
        world: TempleWorld?,
        presentation: AppPresentationState
    ) throws -> URL {
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: pixelWidth,
            height: pixelHeight,
            bitsPerComponent: 8,
            bytesPerRow: pixelWidth * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw NSError(domain: "TempleRenderer", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to allocate CGContext"])
        }

        ctx.interpolationQuality = .high
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)

        renderFrame(
            in: ctx,
            canvasSize: CGSize(width: pixelWidth, height: pixelHeight),
            world: world,
            presentation: presentation
        )

        return try writeCGContextPNG(ctx, to: fileURL)
    }

    @discardableResult
    public static func exportAppIconPNG(to fileURL: URL, size: Int = 1024) throws -> URL {
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: size,
            height: size,
            bitsPerComponent: 8,
            bytesPerRow: size * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw NSError(domain: "TempleRenderer", code: 5, userInfo: [NSLocalizedDescriptionKey: "Failed to allocate Icon CGContext"])
        }
        ctx.interpolationQuality = .high
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)

        TempleMasterAppIcon.render(in: ctx, size: CGFloat(size))

        return try writeCGContextPNG(ctx, to: fileURL)
    }

    @discardableResult
    public static func exportEditorialCoverPNG(
        to fileURL: URL,
        pixelWidth: Int = 960,
        pixelHeight: Int = 600
    ) throws -> URL {
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: pixelWidth,
            height: pixelHeight,
            bitsPerComponent: 8,
            bytesPerRow: pixelWidth * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw NSError(domain: "TempleRenderer", code: 9, userInfo: [NSLocalizedDescriptionKey: "Failed to allocate Cover CGContext"])
        }
        ctx.interpolationQuality = .high
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)

        TempleMasterAppIcon.renderEditorialCover(
            in: ctx,
            canvasSize: CGSize(width: pixelWidth, height: pixelHeight)
        )

        return try writeCGContextPNG(ctx, to: fileURL)
    }

    @discardableResult
    public static func exportEditorialHeroPNG(
        to fileURL: URL,
        pixelWidth: Int = 1600,
        pixelHeight: Int = 900
    ) throws -> URL {
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: pixelWidth,
            height: pixelHeight,
            bitsPerComponent: 8,
            bytesPerRow: pixelWidth * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw NSError(domain: "TempleRenderer", code: 10, userInfo: [NSLocalizedDescriptionKey: "Failed to allocate Hero CGContext"])
        }
        ctx.interpolationQuality = .high
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)

        TempleMasterAppIcon.renderEditorialHeroBanner(
            in: ctx,
            canvasSize: CGSize(width: pixelWidth, height: pixelHeight)
        )

        return try writeCGContextPNG(ctx, to: fileURL)
    }

    private static func writeCGContextPNG(_ ctx: CGContext, to fileURL: URL) throws -> URL {
        guard let cgImage = ctx.makeImage() else {
            throw NSError(domain: "TempleRenderer", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to create CGImage"])
        }
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard let dest = CGImageDestinationCreateWithURL(fileURL as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            throw NSError(domain: "TempleRenderer", code: 3, userInfo: [NSLocalizedDescriptionKey: "Failed to create PNG destination"])
        }
        CGImageDestinationAddImage(dest, cgImage, nil)
        guard CGImageDestinationFinalize(dest) else {
            throw NSError(domain: "TempleRenderer", code: 4, userInfo: [NSLocalizedDescriptionKey: "Failed to finalize PNG write"])
        }
        return fileURL
    }
}
