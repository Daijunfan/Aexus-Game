import Foundation
import AppKit
import CoreGraphics
import CoreText
import ImageIO
import Darwin
import OldGamesArcade
import OldGamesCore

public enum EditorialArtworkStyle: String, Sendable, CaseIterable, Codable {
    case heroBanner      // 1600x900 @2x editorial wide banner (left 45% darker scrim-friendly balance for crisp hero text!)
    case cardCover       // 960x600 @2x App Store 16:10 card cover
    case showcaseScene1  // 1280x800 @2x gameplay/world showcase plate 1
    case showcaseScene2  // 1280x800 @2x gameplay/world showcase plate 2
    case fallbackIcon    // 512x512 @2x squircle game icon when .app is not yet installed

    public var pixelDimensions: (width: Int, height: Int) {
        switch self {
        case .heroBanner:
            return (1600, 900)
        case .cardCover:
            return (960, 600)
        case .showcaseScene1, .showcaseScene2:
            return (1280, 800)
        case .fallbackIcon:
            return (512, 512)
        }
    }

    public var logicalPointSize: NSSize {
        let dims = pixelDimensions
        return NSSize(width: CGFloat(dims.width) * 0.5, height: CGFloat(dims.height) * 0.5)
    }
}

public enum EditorialArtworkRenderer {

    // MARK: - Thread-Safe Sendable CGImage Cache

    private final class ArtworkCacheBox: @unchecked Sendable {
        private let lock = NSLock()
        private let storage: NSCache<NSString,CGImage> = {
            let cache = NSCache<NSString,CGImage>(); cache.totalCostLimit = 64 * 1024 * 1024; return cache
        }()

        func image(forKey key: String) -> CGImage? {
            lock.lock()
            defer { lock.unlock() }
            return storage.object(forKey:key as NSString)
        }

        func store(_ image: CGImage, forKey key: String) {
            lock.lock()
            storage.setObject(image,forKey:key as NSString,cost:image.bytesPerRow * image.height)
            lock.unlock()
        }
    }

    private static let cacheBox = ArtworkCacheBox()

    private enum GameVisualIdentity {
        case superMario
        case fireboyWatergirl
        case genericRetro
    }

    // MARK: - Public Contract APIs

    public static func renderArtworkCGImage(for game: DiscoveredGame, style: EditorialArtworkStyle) -> CGImage {
        if let cartridge = ArcadeLibrary.game(game.id) {
            let dims = style.pixelDimensions
            let tick = style == .showcaseScene2 ? 108 : style == .showcaseScene1 ? 24 : 68
            if let frame = ArcadeImage.preview(cartridge,tick:tick,level:style == .showcaseScene2 ? 2 : 1,width:dims.width,height:dims.height) {
                if style == .cardCover { return cartridgeSleeve(frame,game:game) ?? frame }
                return frame
            }
        }
        if let customOverride = loadCustomOverrideCGImage(for: game, style: style) {
            return customOverride
        }

        let dims = style.pixelDimensions
        let width = max(16, dims.width)
        let height = max(16, dims.height)
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return makeFallbackSinglePixelCGImage()
        }

        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)
        ctx.interpolationQuality = .high

        let canvas = CGRect(x: 0, y: 0, width: CGFloat(width), height: CGFloat(height))
        let identity = detectIdentity(for: game)

        switch style {
        case .fallbackIcon:
            renderSquircleFallbackIcon(in: ctx, pixelSize: width, game: game, identity: identity)
        case .heroBanner, .cardCover, .showcaseScene1, .showcaseScene2:
            switch identity {
            case .superMario:
                renderSuperMarioArtwork(in: ctx, canvas: canvas, style: style)
            case .fireboyWatergirl:
                renderFireboyWatergirlArtwork(in: ctx, canvas: canvas, style: style)
            case .genericRetro:
                renderGenericArcadeArtwork(in: ctx, canvas: canvas, game: game, style: style)
            }
        }

        return ctx.makeImage() ?? makeFallbackSinglePixelCGImage()
    }

    private static func cartridgeSleeve(_ frame:CGImage,game:DiscoveredGame) -> CGImage? {
        let w=960, h=600
        guard let ctx=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let board = ["pack08","pack11","pack13","pack14","pack15","pack18"].contains(String(game.id.prefix(6)))
        let crop = CGRect(x:board ? 22:30,y:52,width:board ? 565:900,height:board ? 465:475)
        let scene = frame.cropping(to:crop) ?? frame
        let scale = max(CGFloat(w)/CGFloat(scene.width),CGFloat(h)/CGFloat(scene.height))
        let sw=CGFloat(scene.width)*scale, sh=CGFloat(scene.height)*scale
        ctx.draw(scene,in:CGRect(x:(CGFloat(w)-sw)/2,y:(CGFloat(h)-sh)/2,width:sw,height:sh))
        let colors = [CGColor(gray:0.025,alpha:0.86),CGColor(gray:0.045,alpha:0.0)] as CFArray
        if let gradient=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:colors,locations:[0,1]) {
            ctx.drawLinearGradient(gradient,start:CGPoint(x:0,y:80),end:CGPoint(x:0,y:345),options:[.drawsBeforeStartLocation])
        }
        ctx.translateBy(x:0,y:CGFloat(h)); ctx.scaleBy(x:1,y:-1)
        let c=Canvas(ctx), rgb=UInt32(game.accentHex.dropFirst(),radix:16) ?? 0x66D8BB
        c.rect(40,405,52,6,rgb)
        let title=game.subtitle.uppercased()
        let size = min(47.0,1300.0/Double(max(1,title.count)))
        c.text(title,39,418,size,0xFFF5DD)
        return ctx.makeImage()
    }
    public static func renderArtworkNSImage(for game: DiscoveredGame, style: EditorialArtworkStyle) -> NSImage {
        let cg = renderArtworkCGImage(for: game, style: style)
        return NSImage(cgImage: cg, size: style.logicalPointSize)
    }

    public static func resolveGameIcon(for game: DiscoveredGame, size: Int = 256) -> NSImage {
        let clampedPointSize = max(16, min(1024, size))
        let targetPixels = max(32, min(1024, clampedPointSize * 2))
        let cacheKey = [
            "icon",
            game.id,
            "\(targetPixels)",
            "\(game.installState.isInstalled)",
            game.installedAppPath ?? "",
            game.iconImagePath ?? ""
        ].joined(separator: "|")

        if let cachedCG = cacheBox.image(forKey: cacheKey) {
            return NSImage(cgImage: cachedCG, size: NSSize(width: clampedPointSize, height: clampedPointSize))
        }

        if let cartridge = ArcadeLibrary.game(game.id),
           let frame = ArcadeImage.preview(cartridge,tick:24,width:targetPixels * 16/9,height:targetPixels),
           let square = frame.cropping(to:CGRect(x:(frame.width-targetPixels)/2,y:0,width:targetPixels,height:targetPixels)) {
            cacheBox.store(square,forKey:cacheKey)
            return NSImage(cgImage:square,size:NSSize(width:clampedPointSize,height:clampedPointSize))
        }
        if let iconPath = game.iconImagePath,
           !iconPath.isEmpty,
           let diskCG = loadCGImageFromDisk(path: iconPath, preferredPixelSize: targetPixels) {
            cacheBox.store(diskCG, forKey: cacheKey)
            return NSImage(cgImage: diskCG, size: NSSize(width: clampedPointSize, height: clampedPointSize))
        }

        if let appBundlePath = resolvedInstalledAppBundlePath(for: game),
           let icnsPath = locateBundleIconPath(appBundlePath: appBundlePath),
           let bundleCG = loadCGImageFromDisk(path: icnsPath, preferredPixelSize: targetPixels) {
            cacheBox.store(bundleCG, forKey: cacheKey)
            return NSImage(cgImage: bundleCG, size: NSSize(width: clampedPointSize, height: clampedPointSize))
        }

        let fallbackCG = renderSquircleFallbackCGImage(for: game, pixelSize: max(256, targetPixels))
        cacheBox.store(fallbackCG, forKey: cacheKey)
        return NSImage(cgImage: fallbackCG, size: NSSize(width: clampedPointSize, height: clampedPointSize))
    }

    public static func cachedArtwork(for game: DiscoveredGame, style: EditorialArtworkStyle) -> NSImage {
        let cacheKey = "\(game.id)|\(style.rawValue)|\(game.installState.isInstalled)|\(game.accentHex)|\(game.secondaryAccentHex)"
        if let cachedCG = cacheBox.image(forKey: cacheKey) {
            return NSImage(cgImage: cachedCG, size: style.logicalPointSize)
        }
        let rendered = renderArtworkCGImage(for: game, style: style)
        cacheBox.store(rendered, forKey: cacheKey)
        return NSImage(cgImage: rendered, size: style.logicalPointSize)
    }

    // MARK: - Identity & Disk Image Resolution

    private static func detectIdentity(for game: DiscoveredGame) -> GameVisualIdentity {
        let slug = game.id.lowercased()
        let title = game.title.lowercased()
        let bundle = (game.bundleIdentifier ?? "").lowercased()

        if slug.contains("mario") || bundle.contains("supermariobros") || title.contains("mario") {
            return .superMario
        }
        if slug.contains("fireboy") || slug.contains("watergirl") || bundle.contains("fireboywatergirl")
            || (title.contains("fireboy") && title.contains("watergirl")) {
            return .fireboyWatergirl
        }
        return .genericRetro
    }

    private static func loadCustomOverrideCGImage(for game: DiscoveredGame, style: EditorialArtworkStyle) -> CGImage? {
        let candidatePath: String?
        switch style {
        case .heroBanner:
            candidatePath = game.heroArtworkPath
        case .cardCover:
            candidatePath = nil
        case .showcaseScene1:
            candidatePath = game.screenshotPaths.first
        case .showcaseScene2:
            candidatePath = game.screenshotPaths.count >= 2 ? game.screenshotPaths[1] : nil
        case .fallbackIcon:
            candidatePath = game.iconImagePath
        }

        guard let path = candidatePath, !path.isEmpty else {
            return nil
        }
        return loadCGImageFromDisk(path: path, preferredPixelSize: style.pixelDimensions.width)
    }

    private static func resolvedInstalledAppBundlePath(for game: DiscoveredGame) -> String? {
        if case .installed(let appPath, _, _) = game.installState,
           FileManager.default.fileExists(atPath: appPath) {
            return appPath
        }
        if let explicit = game.installedAppPath, FileManager.default.fileExists(atPath: explicit) {
            return explicit
        }
        if !game.appBundleName.isEmpty {
            let sysCandidate = "/Applications/\(game.appBundleName)"
            if FileManager.default.fileExists(atPath: sysCandidate) {
                return sysCandidate
            }
        }
        return nil
    }

    private static func locateBundleIconPath(appBundlePath: String) -> String? {
        let fm = FileManager.default
        let contentsURL = URL(fileURLWithPath: appBundlePath).appendingPathComponent("Contents", isDirectory: true)
        let resourcesURL = contentsURL.appendingPathComponent("Resources", isDirectory: true)
        let plistURL = contentsURL.appendingPathComponent("Info.plist")

        if let plistData = try? Data(contentsOf: plistURL),
           let plistObj = try? PropertyListSerialization.propertyList(from: plistData, options: [], format: nil),
           let dict = plistObj as? [String: Any],
           let rawIconName = dict["CFBundleIconFile"] as? String,
           !rawIconName.isEmpty {
            let fileName = rawIconName.lowercased().hasSuffix(".icns") ? rawIconName : "\(rawIconName).icns"
            let candidate = resourcesURL.appendingPathComponent(fileName).path
            if fm.fileExists(atPath: candidate) {
                return candidate
            }
        }

        let defaultICNS = resourcesURL.appendingPathComponent("AppIcon.icns").path
        if fm.fileExists(atPath: defaultICNS) {
            return defaultICNS
        }
        return nil
    }

    private static func loadCGImageFromDisk(path: String, preferredPixelSize: Int) -> CGImage? {
        guard FileManager.default.fileExists(atPath: path) else { return nil }
        let fileURL = URL(fileURLWithPath: path)
        if let source = CGImageSourceCreateWithURL(fileURL as CFURL, nil) {
            let count = CGImageSourceGetCount(source)
            if count > 0 {
                var bestIndex = 0
                var bestWidth = 0
                for idx in 0..<count {
                    let props = CGImageSourceCopyPropertiesAtIndex(source, idx, nil) as? [CFString: Any]
                    let w = (props?[kCGImagePropertyPixelWidth] as? Int) ?? 0
                    if w > bestWidth {
                        bestWidth = w
                        bestIndex = idx
                    }
                    if w >= preferredPixelSize && (bestWidth < preferredPixelSize || w < bestWidth) {
                        bestWidth = w
                        bestIndex = idx
                    }
                }
                if let cg = CGImageSourceCreateImageAtIndex(source, bestIndex, nil),
                   cg.width > 0, cg.height > 0 {
                    return cg
                }
            }
        }

        if let nsImg = NSImage(contentsOfFile: path) {
            var rect = NSRect(x: 0, y: 0, width: preferredPixelSize, height: preferredPixelSize)
            if let cg = nsImg.cgImage(forProposedRect: &rect, context: nil, hints: nil),
               cg.width > 0, cg.height > 0 {
                return cg
            }
        }
        return nil
    }

    private static func renderSquircleFallbackCGImage(for game: DiscoveredGame, pixelSize: Int) -> CGImage {
        let side = max(32, min(1024, pixelSize))
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: side,
            height: side,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return makeFallbackSinglePixelCGImage()
        }
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)
        ctx.interpolationQuality = .high
        renderSquircleFallbackIcon(in: ctx, pixelSize: side, game: game, identity: detectIdentity(for: game))
        return ctx.makeImage() ?? makeFallbackSinglePixelCGImage()
    }

    private static func makeFallbackSinglePixelCGImage() -> CGImage {
        let bytes: [UInt8] = [20, 24, 41, 255]
        let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let data = Data(bytes) as CFData
        if let provider = CGDataProvider(data: data),
           let cg = CGImage(
               width: 1,
               height: 1,
               bitsPerComponent: 8,
               bitsPerPixel: 32,
               bytesPerRow: 4,
               space: space,
               bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
               provider: provider,
               decode: nil,
               shouldInterpolate: false,
               intent: .defaultIntent
           ) {
            return cg
        }
        let devSpace = CGColorSpaceCreateDeviceRGB()
        if let devProvider = CGDataProvider(data: Data([0, 0, 0, 255]) as CFData),
           let fallbackCG = CGImage(
               width: 1,
               height: 1,
               bitsPerComponent: 8,
               bitsPerPixel: 32,
               bytesPerRow: 4,
               space: devSpace,
               bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
               provider: devProvider,
               decode: nil,
               shouldInterpolate: false,
               intent: .defaultIntent
           ) {
            return fallbackCG
        }
        Darwin.abort()
    }

    // MARK: - 1. SUPER MARIO BROS. (1985 NES Pixel Art + Apple Arcade Depth)

    private static func renderSuperMarioArtwork(
        in ctx: CGContext,
        canvas: CGRect,
        style: EditorialArtworkStyle
    ) {
        switch style {
        case .heroBanner:
            renderMarioHeroBanner(in: ctx, canvas: canvas)
        case .cardCover:
            renderMarioCardCover(in: ctx, canvas: canvas)
        case .showcaseScene1:
            renderMarioOverworldShowcase(in: ctx, canvas: canvas)
        case .showcaseScene2:
            renderMarioBowserCastleShowcase(in: ctx, canvas: canvas)
        case .fallbackIcon:
            renderSquircleFallbackIcon(in: ctx, pixelSize: Int(canvas.width), game: nil, identity: .superMario)
        }
    }

    private static func renderMarioHeroBanner(in ctx: CGContext, canvas: CGRect) {
        let w = canvas.width
        let h = canvas.height

        // Deep twilight-indigo left transitioning into iconic NES #5C94FC overworld blue on the right
        drawLinearGradient(
            in: ctx,
            colors: [
                srgbHex(0x0B1026),
                srgbHex(0x16285A),
                srgbHex(0x2F5BB8),
                srgbHex(0x5C94FC)
            ],
            locations: [0.0, 0.34, 0.62, 1.0],
            start: CGPoint(x: 0, y: h * 0.52),
            end: CGPoint(x: w, y: h * 0.48)
        )

        // Warm golden arcade bloom behind the right-side action stage
        drawRadialGlow(
            in: ctx,
            center: CGPoint(x: w * 0.68, y: h * 0.56),
            innerRadius: 24,
            outerRadius: 430,
            innerColor: srgbHex(0xFCD868, alpha: 0.32),
            outerColor: srgbHex(0x5C94FC, alpha: 0.0)
        )

        // Subtle pixel starfield in upper-left twilight sky
        let starCoords: [(CGFloat, CGFloat, CGFloat)] = [
            (120, 790, 4), (240, 830, 4), (360, 760, 6), (480, 820, 4),
            (610, 785, 5), (190, 680, 4), (420, 690, 4), (730, 835, 5)
        ]
        for (sx, sy, ss) in starCoords {
            ctx.setFillColor(srgbHex(0xFCFCF8, alpha: 0.48))
            ctx.fill(CGRect(x: sx, y: sy, width: ss, height: ss))
        }

        // Crisp NES clouds staged inside 3.3:1 Hero safe-zone (y: 220..680)
        drawNESCloud(in: ctx, origin: CGPoint(x: 780, y: 594), pixel: 5.5)
        drawNESCloud(in: ctx, origin: CGPoint(x: 1120, y: 618), pixel: 6.0)
        drawNESCloud(in: ctx, origin: CGPoint(x: 1410, y: 584), pixel: 5.0)

        let groundHeight: CGFloat = 236
        // Classic NES hills & bushes sitting directly on visible Hero horizon (y = 236)
        drawNESHill(in: ctx, baseCenterX: 830, baseY: groundHeight, width: 236, height: 118)
        drawNESHill(in: ctx, baseCenterX: 1250, baseY: groundHeight, width: 172, height: 86)
        drawNESBush(in: ctx, origin: CGPoint(x: 990, y: groundHeight), pixel: 4.8)

        // Full-width brick cobblestone ground extending down to y=0 so both 16:9 and 3.3:1 crops show solid ground
        drawNESGroundStrip(in: ctx, width: w, groundHeight: groundHeight, tileSize: 59)

        // Right-side World 1-1 stage elements (x: 740..1550, y: 236..672)
        let blockSize: CGFloat = 56
        let rowY: CGFloat = groundHeight + 172

        // Brick + ? Block cluster
        drawNESQuestionBlock(in: ctx, rect: CGRect(x: 752, y: rowY, width: blockSize, height: blockSize), glowing: false)
        drawNESBrickTile(in: ctx, rect: CGRect(x: 888, y: rowY, width: blockSize, height: blockSize))
        // Punched / elevated golden ? block with popping coin & Super Mushroom
        drawNESQuestionBlock(in: ctx, rect: CGRect(x: 944, y: rowY + 12, width: blockSize, height: blockSize), glowing: true)
        drawNESBrickTile(in: ctx, rect: CGRect(x: 1000, y: rowY, width: blockSize, height: blockSize))
        drawNESQuestionBlock(in: ctx, rect: CGRect(x: 1056, y: rowY, width: blockSize, height: blockSize), glowing: false)
        drawNESQuestionBlock(in: ctx, rect: CGRect(x: 944, y: rowY + 180, width: blockSize, height: blockSize), glowing: true)

        // Popping Gold Coins & Super Mushroom
        drawNESCoin(in: ctx, center: CGPoint(x: 972, y: rowY + 108), pixel: 4.5)
        drawNESCoin(in: ctx, center: CGPoint(x: 780, y: rowY + 94), pixel: 4.2)
        drawNESSuperMushroom(in: ctx, origin: CGPoint(x: 1004, y: rowY + blockSize), pixel: 3.6)

        // Classic Green Warp Pipe
        drawNESWarpPipe(in: ctx, x: 1162, groundY: groundHeight, width: 104, height: 152)

        // Goomba Patrol standing cleanly on visible ground top (y = 236)
        drawNESGoomba(in: ctx, origin: CGPoint(x: 842, y: groundHeight), pixel: 3.8)
        drawNESGoomba(in: ctx, origin: CGPoint(x: 1066, y: groundHeight), pixel: 3.8)

        // Staircase & World 1-1 Flagpole on far right
        let stairTile: CGFloat = 40
        for step in 0..<4 {
            for col in step..<4 {
                drawNESHardBlock(
                    in: ctx,
                    rect: CGRect(
                        x: 1318 + CGFloat(col) * stairTile,
                        y: groundHeight + CGFloat(step) * stairTile,
                        width: stairTile,
                        height: stairTile
                    )
                )
            }
        }
        drawNESFlagpole(in: ctx, baseX: 1524, groundY: groundHeight, poleHeight: 382)

        // Heroic Jumping Mario punching the glowing ? block!
        drawNESMarioJumpSprite(in: ctx, origin: CGPoint(x: 912, y: rowY - 92), pixel: 5.0)

        // Left 46% smooth editorial dark scrim so white Hero spotlight typography pops with 15:1 contrast
        drawEditorialLeftScrim(in: ctx, canvas: canvas, baseColor: 0x090D1E, maxAlpha: 0.86, fadeEndFraction: 0.56)
    }

    private static func renderMarioCardCover(in ctx: CGContext, canvas: CGRect) {
        let w = canvas.width
        let h = canvas.height

        drawLinearGradient(
            in: ctx,
            colors: [srgbHex(0x2D5BE3), srgbHex(0x5C94FC), srgbHex(0x76AAFF)],
            locations: [0.0, 0.52, 1.0],
            start: CGPoint(x: w * 0.5, y: h),
            end: CGPoint(x: w * 0.5, y: 0)
        )

        drawNESCloud(in: ctx, origin: CGPoint(x: 96, y: 458), pixel: 5)
        drawNESCloud(in: ctx, origin: CGPoint(x: 640, y: 476), pixel: 5.5)

        let groundH: CGFloat = 96
        drawNESHill(in: ctx, baseCenterX: 230, baseY: groundH, width: 240, height: 124)
        drawNESBush(in: ctx, origin: CGPoint(x: 490, y: groundH), pixel: 4.5)
        drawNESGroundStrip(in: ctx, width: w, groundHeight: groundH, tileSize: 48)

        let bSize: CGFloat = 56
        let rowY: CGFloat = groundH + 172
        drawNESBrickTile(in: ctx, rect: CGRect(x: 244, y: rowY, width: bSize, height: bSize))
        drawNESQuestionBlock(in: ctx, rect: CGRect(x: 300, y: rowY + 12, width: bSize, height: bSize), glowing: true)
        drawNESBrickTile(in: ctx, rect: CGRect(x: 356, y: rowY, width: bSize, height: bSize))
        drawNESQuestionBlock(in: ctx, rect: CGRect(x: 412, y: rowY, width: bSize, height: bSize), glowing: false)

        drawNESCoin(in: ctx, center: CGPoint(x: 328, y: rowY + 114), pixel: 4.5)
        drawNESSuperMushroom(in: ctx, origin: CGPoint(x: 414, y: rowY + bSize), pixel: 3.6)

        drawNESWarpPipe(in: ctx, x: 616, groundY: groundH, width: 100, height: 156)
        drawNESGoomba(in: ctx, origin: CGPoint(x: 516, y: groundH), pixel: 3.8)
        drawNESFlagpole(in: ctx, baseX: 836, groundY: groundH, poleHeight: 370)
        drawNESMarioJumpSprite(in: ctx, origin: CGPoint(x: 282, y: rowY - 94), pixel: 5.0)

        // Subtle bottom vignette for clean card edge framing
        drawLinearGradient(
            in: ctx,
            colors: [srgbHex(0x000000, alpha: 0.0), srgbHex(0x090D1C, alpha: 0.28)],
            locations: [0.0, 1.0],
            start: CGPoint(x: w * 0.5, y: groundH + 40),
            end: CGPoint(x: w * 0.5, y: 0)
        )
    }

    private static func renderMarioOverworldShowcase(in ctx: CGContext, canvas: CGRect) {
        let w = canvas.width
        let h = canvas.height

        // Pure NES #5C94FC sky
        ctx.setFillColor(srgbHex(0x5C94FC))
        ctx.fill(canvas)

        let groundH: CGFloat = 112
        drawNESCloud(in: ctx, origin: CGPoint(x: 110, y: 610), pixel: 6)
        drawNESCloud(in: ctx, origin: CGPoint(x: 560, y: 642), pixel: 6)
        drawNESCloud(in: ctx, origin: CGPoint(x: 980, y: 598), pixel: 6)

        drawNESHill(in: ctx, baseCenterX: 210, baseY: groundH, width: 280, height: 146)
        drawNESHill(in: ctx, baseCenterX: 820, baseY: groundH, width: 200, height: 102)
        drawNESBush(in: ctx, origin: CGPoint(x: 420, y: groundH), pixel: 5)
        drawNESGroundStrip(in: ctx, width: w, groundHeight: groundH, tileSize: 56)

        let tile: CGFloat = 56
        let row1Y: CGFloat = groundH + 196
        let row2Y: CGFloat = row1Y + 196

        drawNESQuestionBlock(in: ctx, rect: CGRect(x: 168, y: row1Y, width: tile, height: tile), glowing: true)
        for i in 0..<5 {
            let bx = 336 + CGFloat(i) * tile
            if i % 2 == 1 {
                drawNESQuestionBlock(in: ctx, rect: CGRect(x: bx, y: row1Y, width: tile, height: tile), glowing: i == 1)
            } else {
                drawNESBrickTile(in: ctx, rect: CGRect(x: bx, y: row1Y, width: tile, height: tile))
            }
        }
        drawNESQuestionBlock(in: ctx, rect: CGRect(x: 448, y: row2Y, width: tile, height: tile), glowing: true)

        drawNESSuperMushroom(in: ctx, origin: CGPoint(x: 394, y: row1Y + tile), pixel: 3.6)
        drawNESCoin(in: ctx, center: CGPoint(x: 476, y: row2Y + 96), pixel: 4.5)

        drawNESWarpPipe(in: ctx, x: 704, groundY: groundH, width: 104, height: 140)
        drawNESWarpPipe(in: ctx, x: 912, groundY: groundH, width: 104, height: 212)

        drawNESGoomba(in: ctx, origin: CGPoint(x: 548, y: groundH), pixel: 4)
        drawNESGoomba(in: ctx, origin: CGPoint(x: 832, y: groundH), pixel: 4)
        drawNESMarioJumpSprite(in: ctx, origin: CGPoint(x: 268, y: groundH + 62), pixel: 4.8)
        drawNESFlagpole(in: ctx, baseX: 1148, groundY: groundH, poleHeight: 480)

        // Authentic 1985 Arcade Top HUD Bar
        drawStyledText(in: ctx, text: "MARIO", position: CGPoint(x: 92, y: h - 54), fontSize: 24, color: srgbHex(0xFCFCF8), bold: true, monospaced: true)
        drawStyledText(in: ctx, text: "024850", position: CGPoint(x: 92, y: h - 84), fontSize: 24, color: srgbHex(0xFCFCF8), bold: true, monospaced: true)
        drawNESCoin(in: ctx, center: CGPoint(x: 438, y: h - 72), pixel: 3.0)
        drawStyledText(in: ctx, text: "x 19", position: CGPoint(x: 462, y: h - 84), fontSize: 24, color: srgbHex(0xFCFCF8), bold: true, monospaced: true)
        drawStyledText(in: ctx, text: "WORLD", position: CGPoint(x: 742, y: h - 54), fontSize: 24, color: srgbHex(0xFCFCF8), bold: true, monospaced: true)
        drawStyledText(in: ctx, text: " 1-1", position: CGPoint(x: 742, y: h - 84), fontSize: 24, color: srgbHex(0xFCFCF8), bold: true, monospaced: true)
        drawStyledText(in: ctx, text: "TIME", position: CGPoint(x: 1076, y: h - 54), fontSize: 24, color: srgbHex(0xFCFCF8), bold: true, monospaced: true)
        drawStyledText(in: ctx, text: " 368", position: CGPoint(x: 1076, y: h - 84), fontSize: 24, color: srgbHex(0xFCFCF8), bold: true, monospaced: true)
    }

    private static func renderMarioBowserCastleShowcase(in ctx: CGContext, canvas: CGRect) {
        let w = canvas.width
        let h = canvas.height

        // Deep NES castle black cavern with molten upward lava glow
        ctx.setFillColor(srgbHex(0x07070C))
        ctx.fill(canvas)

        drawLinearGradient(
            in: ctx,
            colors: [srgbHex(0xD82800, alpha: 0.42), srgbHex(0xD82800, alpha: 0.0)],
            locations: [0.0, 1.0],
            start: CGPoint(x: w * 0.5, y: 90),
            end: CGPoint(x: w * 0.5, y: 420)
        )

        // Top stone castle ceiling masonry
        let stoneSize: CGFloat = 52
        for row in 0..<2 {
            let y = h - 132 - CGFloat(row) * stoneSize
            var x: CGFloat = 0
            while x < w {
                drawNESCastleStone(in: ctx, rect: CGRect(x: x, y: y, width: stoneSize, height: stoneSize))
                x += stoneSize
            }
        }

        // Left & right stone castle piers + molten lava pit in center
        let lavaTopY: CGFloat = 118
        ctx.setFillColor(srgbHex(0xD82800))
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: lavaTopY))
        // Lava bright crest waves
        var waveX: CGFloat = 0
        while waveX < w {
            ctx.setFillColor(srgbHex(0xFC9838))
            ctx.fill(CGRect(x: waveX, y: lavaTopY - 12, width: 28, height: 12))
            ctx.setFillColor(srgbHex(0xFCD868))
            ctx.fill(CGRect(x: waveX + 6, y: lavaTopY - 6, width: 14, height: 6))
            waveX += 44
        }

        // Left stone approach ledge
        for r in 0..<4 {
            for c in 0..<6 {
                drawNESCastleStone(
                    in: ctx,
                    rect: CGRect(x: CGFloat(c) * stoneSize, y: CGFloat(r) * stoneSize, width: stoneSize, height: stoneSize)
                )
            }
        }

        // Castle Drawbridge across lava + diagonal chain + Golden Axe
        let bridgeY: CGFloat = 208
        for seg in 0..<13 {
            let bx = 312 + CGFloat(seg) * 48
            ctx.setFillColor(srgbHex(0xAC7C00))
            ctx.fill(CGRect(x: bx, y: bridgeY, width: 46, height: 22))
            ctx.setFillColor(srgbHex(0xFCA044))
            ctx.fill(CGRect(x: bx + 4, y: bridgeY + 14, width: 38, height: 6))
        }

        // Right-end stone abutment & Golden Axe
        for r in 0..<5 {
            for c in 0..<5 {
                drawNESCastleStone(
                    in: ctx,
                    rect: CGRect(x: 980 + CGFloat(c) * stoneSize, y: CGFloat(r) * stoneSize, width: stoneSize, height: stoneSize)
                )
            }
        }

        // Chain & Axe
        ctx.setStrokeColor(srgbHex(0xBCBCBC))
        ctx.setLineWidth(6)
        ctx.setLineDash(phase: 0, lengths: [10, 8])
        ctx.move(to: CGPoint(x: 920, y: bridgeY + 22))
        ctx.addLine(to: CGPoint(x: 980, y: bridgeY + 92))
        ctx.strokePath()
        ctx.setLineDash(phase: 0, lengths: [])

        // Golden Axe Post
        ctx.setFillColor(srgbHex(0xFCD868))
        ctx.fill(CGRect(x: 988, y: 260, width: 12, height: 56))
        ctx.setFillColor(srgbHex(0xFCA044))
        ctx.fill(CGRect(x: 966, y: 286, width: 44, height: 28))

        // Rotating Firebar in center
        drawNESCastleStone(in: ctx, rect: CGRect(x: 560, y: 364, width: stoneSize, height: stoneSize))
        for step in 0..<6 {
            let dist = CGFloat(step) * 26.0
            let fx = 586 + cos(0.68) * dist
            let fy = 390 + sin(0.68) * dist
            ctx.setFillColor(srgbHex(0xD82800))
            ctx.fillEllipse(in: CGRect(x: fx - 11, y: fy - 11, width: 22, height: 22))
            ctx.setFillColor(srgbHex(0xFCD868))
            ctx.fillEllipse(in: CGRect(x: fx - 5, y: fy - 5, width: 10, height: 10))
        }

        // Stylized Pixel Bowser Silhouette on right bridge end
        drawNESBowserSilhouette(in: ctx, origin: CGPoint(x: 760, y: bridgeY + 22), pixel: 4.5)

        // Fire Mario leaping from left ledge firing twin fireballs
        drawNESMarioJumpSprite(in: ctx, origin: CGPoint(x: 236, y: bridgeY + 64), pixel: 4.8, fireFlowerPalette: true)
        for (fx, fy) in [(CGFloat(368), CGFloat(310)), (CGFloat(438), CGFloat(282))] {
            ctx.setFillColor(srgbHex(0xD82800))
            ctx.fillEllipse(in: CGRect(x: fx - 10, y: fy - 10, width: 20, height: 20))
            ctx.setFillColor(srgbHex(0xFCD868))
            ctx.fillEllipse(in: CGRect(x: fx - 5, y: fy - 5, width: 10, height: 10))
        }

        // Top HUD
        drawStyledText(in: ctx, text: "MARIO", position: CGPoint(x: 92, y: h - 50), fontSize: 24, color: srgbHex(0xFCFCF8), bold: true, monospaced: true)
        drawStyledText(in: ctx, text: "089400", position: CGPoint(x: 92, y: h - 80), fontSize: 24, color: srgbHex(0xFCFCF8), bold: true, monospaced: true)
        drawNESCoin(in: ctx, center: CGPoint(x: 438, y: h - 68), pixel: 3.0)
        drawStyledText(in: ctx, text: "x 47", position: CGPoint(x: 462, y: h - 80), fontSize: 24, color: srgbHex(0xFCFCF8), bold: true, monospaced: true)
        drawStyledText(in: ctx, text: "WORLD", position: CGPoint(x: 742, y: h - 50), fontSize: 24, color: srgbHex(0xFCFCF8), bold: true, monospaced: true)
        drawStyledText(in: ctx, text: " 8-4", position: CGPoint(x: 742, y: h - 80), fontSize: 24, color: srgbHex(0xFCFCF8), bold: true, monospaced: true)
        drawStyledText(in: ctx, text: "TIME", position: CGPoint(x: 1076, y: h - 50), fontSize: 24, color: srgbHex(0xFCFCF8), bold: true, monospaced: true)
        drawStyledText(in: ctx, text: " 281", position: CGPoint(x: 1076, y: h - 80), fontSize: 24, color: srgbHex(0xFCD868), bold: true, monospaced: true)
    }

    // MARK: - 2. FIREBOY & WATERGIRL (Forest Temple Sanctuary + Elemental Glows)

    private static func renderFireboyWatergirlArtwork(
        in ctx: CGContext,
        canvas: CGRect,
        style: EditorialArtworkStyle
    ) {
        switch style {
        case .heroBanner:
            renderTempleHeroBanner(in: ctx, canvas: canvas)
        case .cardCover:
            renderTempleCardCover(in: ctx, canvas: canvas)
        case .showcaseScene1:
            renderTempleChamberShowcase(in: ctx, canvas: canvas)
        case .showcaseScene2:
            renderTempleMapShowcase(in: ctx, canvas: canvas)
        case .fallbackIcon:
            renderSquircleFallbackIcon(in: ctx, pixelSize: Int(canvas.width), game: nil, identity: .fireboyWatergirl)
        }
    }

    private static func renderTempleHeroBanner(in ctx: CGContext, canvas: CGRect) {
        let w = canvas.width
        let h = canvas.height

        // Deep ancient mossy obsidian stone backdrop
        drawLinearGradient(
            in: ctx,
            colors: [srgbHex(0x070C08), srgbHex(0x101A11), srgbHex(0x172416), srgbHex(0x0D160E)],
            locations: [0.0, 0.42, 0.76, 1.0],
            start: CGPoint(x: 0, y: h * 0.5),
            end: CGPoint(x: w, y: h * 0.5)
        )

        // Subtle stone masonry lines & vaulted temple arches on right half
        drawTempleMasonryGrid(in: ctx, rect: canvas, blockWidth: 96, blockHeight: 54, alpha: 0.18)
        drawTempleConcentricArch(in: ctx, center: CGPoint(x: 1150, y: 150), maxRadius: 620)

        // Tri-elemental volumetric glows staged inside 3.3:1 Hero safe-zone (x: 740..1540, y: 215..680)
        drawRadialGlow(
            in: ctx,
            center: CGPoint(x: 930, y: 400),
            innerRadius: 24,
            outerRadius: 360,
            innerColor: srgbHex(0xFF5A14, alpha: 0.56),
            outerColor: srgbHex(0xFF2800, alpha: 0.0)
        )
        drawRadialGlow(
            in: ctx,
            center: CGPoint(x: 1360, y: 400),
            innerRadius: 24,
            outerRadius: 360,
            innerColor: srgbHex(0x14BEFF, alpha: 0.56),
            outerColor: srgbHex(0x0050FF, alpha: 0.0)
        )
        drawRadialGlow(
            in: ctx,
            center: CGPoint(x: 1145, y: 586),
            innerRadius: 18,
            outerRadius: 250,
            innerColor: srgbHex(0x34F576, alpha: 0.50),
            outerColor: srgbHex(0x109848, alpha: 0.0)
        )

        // Hanging emerald moss vines reaching cleanly into visible top Hero band (y = 580..720)
        for vx in stride(from: CGFloat(680), through: CGFloat(1540), by: 124) {
            let len = CGFloat(220 + Int(vx) % 95)
            drawTempleVine(in: ctx, topX: vx, topY: h, length: len)
        }

        // Bottom carved temple floor + Twin Lava & Crystal Water Basins inside visible y=205..252 band
        let floorH: CGFloat = 250
        ctx.setFillColor(srgbHex(0x162014))
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: floorH))
        ctx.setFillColor(srgbHex(0x2E3F27))
        ctx.fill(CGRect(x: 0, y: floorH - 10, width: w, height: 10))

        drawElementalPool(in: ctx, rect: CGRect(x: 770, y: 196, width: 310, height: 54), isFire: true)
        drawElementalPool(in: ctx, rect: CGRect(x: 1210, y: 196, width: 310, height: 54), isFire: false)

        // Stepped carved stone altar pedestal in center-right (x: 1060..1230)
        ctx.setFillColor(srgbHex(0x212E1E))
        ctx.fill(CGRect(x: 1060, y: floorH, width: 170, height: 52))
        ctx.setStrokeColor(srgbHex(0xB89B4C, alpha: 0.68))
        ctx.setLineWidth(3)
        ctx.stroke(CGRect(x: 1060, y: floorH, width: 170, height: 52))

        // Flickering wall torches
        drawTempleWallTorch(in: ctx, base: CGPoint(x: 750, y: 492))
        drawTempleWallTorch(in: ctx, base: CGPoint(x: 1510, y: 492))

        // Twin Rune Portals in background alcoves
        drawTempleRuneDoor(in: ctx, rect: CGRect(x: 820, y: floorH + 6, width: 82, height: 120), isFire: true)
        drawTempleRuneDoor(in: ctx, rect: CGRect(x: 1380, y: floorH + 6, width: 82, height: 120), isFire: false)

        // Heroic Fireboy & Watergirl leaping cooperatively toward Crown Green Emerald
        drawFireboyCharacter(in: ctx, center: CGPoint(x: 968, y: 416), scale: 1.14)
        drawWatergirlCharacter(in: ctx, center: CGPoint(x: 1318, y: 416), scale: 1.14)

        // Floating Red, Blue & Giant Crown Green Faceted Gems (100% uncropped inside 340pt/360pt Hero banners!)
        drawTempleFacetedGem(in: ctx, center: CGPoint(x: 870, y: 524), radius: 26, hexPrimary: 0xFF3B30, hexHighlight: 0xFFAC8E)
        drawTempleFacetedGem(in: ctx, center: CGPoint(x: 1420, y: 524), radius: 26, hexPrimary: 0x0AC8FF, hexHighlight: 0xB4F2FF)
        drawTempleFacetedGem(in: ctx, center: CGPoint(x: 1145, y: 588), radius: 68, hexPrimary: 0x2AE86B, hexHighlight: 0xBAFFD2)

        // Left 46% smooth dark sanctuary scrim so white Hero spotlight text & buttons shine cleanly
        drawEditorialLeftScrim(in: ctx, canvas: canvas, baseColor: 0x060B07, maxAlpha: 0.88, fadeEndFraction: 0.56)
    }

    private static func renderTempleCardCover(in ctx: CGContext, canvas: CGRect) {
        let w = canvas.width
        let h = canvas.height

        drawLinearGradient(
            in: ctx,
            colors: [srgbHex(0x0B130C), srgbHex(0x162415), srgbHex(0x0D170E)],
            locations: [0.0, 0.55, 1.0],
            start: CGPoint(x: w * 0.5, y: h),
            end: CGPoint(x: w * 0.5, y: 0)
        )

        drawTempleMasonryGrid(in: ctx, rect: canvas, blockWidth: 80, blockHeight: 46, alpha: 0.20)
        drawTempleConcentricArch(in: ctx, center: CGPoint(x: w * 0.5, y: 80), maxRadius: 450)

        drawRadialGlow(
            in: ctx,
            center: CGPoint(x: w * 0.31, y: h * 0.44),
            innerRadius: 16,
            outerRadius: 280,
            innerColor: srgbHex(0xFF5C16, alpha: 0.58),
            outerColor: srgbHex(0xFF2200, alpha: 0.0)
        )
        drawRadialGlow(
            in: ctx,
            center: CGPoint(x: w * 0.69, y: h * 0.44),
            innerRadius: 16,
            outerRadius: 280,
            innerColor: srgbHex(0x18C4FF, alpha: 0.58),
            outerColor: srgbHex(0x0048FF, alpha: 0.0)
        )
        drawRadialGlow(
            in: ctx,
            center: CGPoint(x: w * 0.5, y: h * 0.74),
            innerRadius: 14,
            outerRadius: 190,
            innerColor: srgbHex(0x30F274, alpha: 0.50),
            outerColor: srgbHex(0x108840, alpha: 0.0)
        )

        for vx in stride(from: CGFloat(90), through: w - 90, by: 140) {
            drawTempleVine(in: ctx, topX: vx, topY: h, length: 76 + CGFloat(Int(vx) % 54))
        }

        let floorH: CGFloat = 104
        ctx.setFillColor(srgbHex(0x182315))
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: floorH))
        drawElementalPool(in: ctx, rect: CGRect(x: 72, y: 24, width: 320, height: 64), isFire: true)
        drawElementalPool(in: ctx, rect: CGRect(x: w - 392, y: 24, width: 320, height: 64), isFire: false)

        drawFireboyCharacter(in: ctx, center: CGPoint(x: w * 0.32, y: 256), scale: 1.08)
        drawWatergirlCharacter(in: ctx, center: CGPoint(x: w * 0.68, y: 256), scale: 1.08)
        drawTempleFacetedGem(in: ctx, center: CGPoint(x: w * 0.5, y: h * 0.74), radius: 64, hexPrimary: 0x2AE86B, hexHighlight: 0xBAFFD2)
    }

    private static func renderTempleChamberShowcase(in ctx: CGContext, canvas: CGRect) {
        let w = canvas.width
        let h = canvas.height

        ctx.setFillColor(srgbHex(0x111A10))
        ctx.fill(canvas)
        drawTempleMasonryGrid(in: ctx, rect: canvas, blockWidth: 64, blockHeight: 40, alpha: 0.28)

        // Outer carved stone temple walls
        let wall: CGFloat = 44
        ctx.setFillColor(srgbHex(0x22301E))
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: 84))
        ctx.fill(CGRect(x: 0, y: h - 56, width: w, height: 56))
        ctx.fill(CGRect(x: 0, y: 0, width: wall, height: h))
        ctx.fill(CGRect(x: w - wall, y: 0, width: wall, height: h))

        // Tier 1: Bottom Elemental Pools (Lava + Water)
        drawElementalPool(in: ctx, rect: CGRect(x: 240, y: 22, width: 250, height: 52), isFire: true)
        drawElementalPool(in: ctx, rect: CGRect(x: 640, y: 22, width: 250, height: 52), isFire: false)

        // Tier 2 Stone Platform + 45-degree slope + Lever & Purple Moving Platform
        ctx.setFillColor(srgbHex(0x253520))
        ctx.fill(CGRect(x: wall, y: 252, width: 820, height: 34))
        // 45-degree mossy stone ramp at right
        let ramp = CGMutablePath()
        ramp.move(to: CGPoint(x: 980, y: 84))
        ramp.addLine(to: CGPoint(x: w - wall, y: 84))
        ramp.addLine(to: CGPoint(x: w - wall, y: 286))
        ramp.closeSubpath()
        ctx.addPath(ramp)
        ctx.fillPath()

        // Purple mechanism elevator platform on left
        ctx.setFillColor(srgbHex(0x9A5CFF))
        ctx.fill(CGRect(x: 84, y: 420, width: 156, height: 22))
        ctx.setStrokeColor(srgbHex(0xDFC6FF))
        ctx.setLineWidth(2)
        ctx.stroke(CGRect(x: 84, y: 420, width: 156, height: 22))

        // Tier 3 Upper Exit Gallery
        ctx.setFillColor(srgbHex(0x253520))
        ctx.fill(CGRect(x: 280, y: 508, width: w - wall - 280, height: 34))

        // Toxic green goo hazard on Tier 2
        ctx.setFillColor(srgbHex(0x1FE05A))
        ctx.fill(CGRect(x: 490, y: 268, width: 180, height: 18))

        // Pushable wooden rune crate
        let crateRect = CGRect(x: 720, y: 286, width: 54, height: 54)
        ctx.setFillColor(srgbHex(0x8C5E2A))
        ctx.fill(crateRect)
        ctx.setStrokeColor(srgbHex(0xD4A259))
        ctx.setLineWidth(4)
        ctx.stroke(crateRect)

        // Golden floor lever
        ctx.setStrokeColor(srgbHex(0xF5C84C))
        ctx.setLineWidth(6)
        ctx.move(to: CGPoint(x: 340, y: 286))
        ctx.addLine(to: CGPoint(x: 362, y: 330))
        ctx.strokePath()
        ctx.setFillColor(srgbHex(0x526448))
        ctx.fill(CGRect(x: 320, y: 286, width: 40, height: 12))

        // Twin Rune Exit Doors on Tier 3
        drawTempleRuneDoor(in: ctx, rect: CGRect(x: 980, y: 542, width: 88, height: 132), isFire: true)
        drawTempleRuneDoor(in: ctx, rect: CGRect(x: 1096, y: 542, width: 88, height: 132), isFire: false)

        // Collectible Gems across tiers
        drawTempleFacetedGem(in: ctx, center: CGPoint(x: 365, y: 142), radius: 18, hexPrimary: 0xFF3B30, hexHighlight: 0xFFB49E)
        drawTempleFacetedGem(in: ctx, center: CGPoint(x: 765, y: 142), radius: 18, hexPrimary: 0x0AC8FF, hexHighlight: 0xB8F4FF)
        drawTempleFacetedGem(in: ctx, center: CGPoint(x: 580, y: 368), radius: 22, hexPrimary: 0x2AE86B, hexHighlight: 0xC0FFD8)

        // Fireboy & Watergirl in cooperative mid-stage action
        drawFireboyCharacter(in: ctx, center: CGPoint(x: 420, y: 356), scale: 0.72)
        drawWatergirlCharacter(in: ctx, center: CGPoint(x: 840, y: 612), scale: 0.72)

        // Authentic Top-Center Keystone Clock Arch HUD
        let archRect = CGRect(x: w * 0.5 - 88, y: h - 56, width: 176, height: 52)
        ctx.setFillColor(srgbHex(0x1B2518))
        ctx.fill(archRect)
        ctx.setStrokeColor(srgbHex(0xC2A24E))
        ctx.setLineWidth(3)
        ctx.stroke(archRect)
        ctx.setFillColor(srgbHex(0x38F27E))
        ctx.fillEllipse(in: CGRect(x: archRect.minX + 16, y: archRect.midY - 6, width: 12, height: 12))
        drawStyledText(in: ctx, text: "00:42", position: CGPoint(x: archRect.minX + 44, y: archRect.minY + 14), fontSize: 24, color: srgbHex(0xF6DFA0), bold: true, monospaced: true)
    }

    private static func renderTempleMapShowcase(in ctx: CGContext, canvas: CGRect) {
        let w = canvas.width
        let h = canvas.height

        drawLinearGradient(
            in: ctx,
            colors: [srgbHex(0x0B120C), srgbHex(0x162416), srgbHex(0x0E180F)],
            locations: [0.0, 0.5, 1.0],
            start: CGPoint(x: w * 0.5, y: h),
            end: CGPoint(x: w * 0.5, y: 0)
        )
        drawTempleMasonryGrid(in: ctx, rect: canvas, blockWidth: 72, blockHeight: 44, alpha: 0.22)

        // Carved stone map tablet frame
        let tablet = canvas.insetBy(dx: 84, dy: 64)
        let tabletPath = CGPath(roundedRect: tablet, cornerWidth: 24, cornerHeight: 24, transform: nil)
        ctx.addPath(tabletPath)
        ctx.setFillColor(srgbHex(0x172215, alpha: 0.94))
        ctx.fillPath()
        ctx.addPath(tabletPath)
        ctx.setStrokeColor(srgbHex(0xBFA04C, alpha: 0.82))
        ctx.setLineWidth(4)
        ctx.strokePath()

        drawTempleWallTorch(in: ctx, base: CGPoint(x: 146, y: h * 0.52))
        drawTempleWallTorch(in: ctx, base: CGPoint(x: w - 146, y: h * 0.52))

        // Branching Forest Temple DAG Nodes (5 representative tiers up to Apex)
        let tiers: [[(CGFloat, CGFloat, Int)]] = [
            [(640, 148, 0)],
            [(480, 256, 0), (640, 256, 1), (800, 256, 0)],
            [(380, 376, 2), (550, 376, 0), (730, 376, 1), (900, 376, 2)],
            [(480, 500, 0), (640, 500, 2), (800, 500, 0)],
            [(640, 628, 2)]
        ]

        // Draw golden stone DAG edges
        ctx.saveGState()
        ctx.setStrokeColor(srgbHex(0xC9A852, alpha: 0.72))
        ctx.setLineWidth(4)
        for t in 0..<(tiers.count - 1) {
            for src in tiers[t] {
                for dst in tiers[t + 1] where abs(src.0 - dst.0) <= 230 {
                    ctx.move(to: CGPoint(x: src.0, y: src.1))
                    ctx.addLine(to: CGPoint(x: dst.0, y: dst.1))
                }
            }
        }
        ctx.strokePath()
        ctx.restoreGState()

        // Draw Hexagon (0), Triangle (1), and Emerald Diamond (2) chamber nodes
        var chamberNum = 1
        for (tierIdx, row) in tiers.enumerated() {
            for node in row {
                let pt = CGPoint(x: node.0, y: node.1)
                let radius: CGFloat = tierIdx == tiers.count - 1 ? 38 : 28
                drawTempleDAGNode(in: ctx, center: pt, radius: radius, kind: node.2, label: "\(chamberNum)")
                chamberNum += 3
            }
        }

        drawStyledText(
            in: ctx,
            text: "THE FOREST TEMPLE — 32 CHAMBERS",
            position: CGPoint(x: w * 0.5 - 235, y: h - 116),
            fontSize: 24,
            color: srgbHex(0xF2DC9B),
            bold: true,
            monospaced: false
        )
    }

    // MARK: - 3. DETERMINISTIC FUTURE GAME PROCEDURAL COVER ENGINE

    private static func renderGenericArcadeArtwork(
        in ctx: CGContext,
        canvas: CGRect,
        game: DiscoveredGame,
        style: EditorialArtworkStyle
    ) {
        let w = canvas.width
        let h = canvas.height
        let seed = fnv1a64(game.id)

        let accent = parseHexColor(game.accentHex, fallback: 0xFF9F0A)
        let secondary = parseHexColor(game.secondaryAccentHex, fallback: 0x0A84FF)
        let bg0 = game.heroPaletteHexes.count > 0 ? parseHexColor(game.heroPaletteHexes[0], fallback: 0x0D1021) : parseHexColor("#0D1021", fallback: 0x0D1021)
        let bg1 = game.heroPaletteHexes.count > 1 ? parseHexColor(game.heroPaletteHexes[1], fallback: 0x1A2242) : parseHexColor("#1A2242", fallback: 0x1A2242)

        drawLinearGradient(
            in: ctx,
            colors: [bg0.cgColor(), bg1.cgColor(), srgbHex(0x090C18)],
            locations: [0.0, 0.58, 1.0],
            start: CGPoint(x: 0, y: h),
            end: CGPoint(x: w, y: 0)
        )

        let focalX: CGFloat = (style == .heroBanner) ? w * 0.70 : w * 0.50
        let focalY: CGFloat = h * 0.54

        drawRadialGlow(
            in: ctx,
            center: CGPoint(x: focalX - 90, y: focalY + 30),
            innerRadius: 20,
            outerRadius: min(w, h) * 0.56,
            innerColor: accent.cgColor(alpha: 0.46),
            outerColor: accent.cgColor(alpha: 0.0)
        )
        drawRadialGlow(
            in: ctx,
            center: CGPoint(x: focalX + 120, y: focalY - 40),
            innerRadius: 20,
            outerRadius: min(w, h) * 0.52,
            innerColor: secondary.cgColor(alpha: 0.42),
            outerColor: secondary.cgColor(alpha: 0.0)
        )

        // Perspective synth-arcade horizon grid
        let horizonY = h * 0.34
        ctx.saveGState()
        ctx.setStrokeColor(secondary.cgColor(alpha: 0.24))
        ctx.setLineWidth(1.8)
        for i in 0...8 {
            let t = CGFloat(i) / 8.0
            let y = horizonY * (1.0 - t * t)
            ctx.move(to: CGPoint(x: 0, y: y))
            ctx.addLine(to: CGPoint(x: w, y: y))
        }
        for i in -8...8 {
            let topX = focalX + CGFloat(i) * 42.0
            let botX = focalX + CGFloat(i) * 190.0
            ctx.move(to: CGPoint(x: topX, y: horizonY))
            ctx.addLine(to: CGPoint(x: botX, y: 0))
        }
        ctx.strokePath()
        ctx.restoreGState()

        // Deterministic starlight particles
        var rng = seed
        for _ in 0..<28 {
            rng = rng &* 6364136223846793005 &+ 1442695040888963407
            let px = CGFloat((rng >> 16) % UInt64(max(1, Int(w))))
            let py = horizonY + CGFloat((rng >> 32) % UInt64(max(1, Int(h - horizonY))))
            let sz = CGFloat(2 + ((rng >> 48) % 4))
            ctx.setFillColor(srgbHex(0xFFFFFF, alpha: 0.36))
            ctx.fillEllipse(in: CGRect(x: px, y: py, width: sz, height: sz))
        }

        // Sculpted 3D Collector Cartridge / Arcade Emblem
        let cardW = min(w * 0.34, 340.0)
        let cardH = min(h * 0.56, 360.0)
        let emblemRect = CGRect(x: focalX - cardW * 0.5, y: focalY - cardH * 0.5, width: cardW, height: cardH)
        let emblemPath = CGPath(roundedRect: emblemRect, cornerWidth: 32, cornerHeight: 32, transform: nil)

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -16), blur: 32, color: srgbHex(0x000000, alpha: 0.55))
        ctx.addPath(emblemPath)
        ctx.setFillColor(srgbHex(0x161B2E))
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(emblemPath)
        ctx.clip()
        drawLinearGradient(
            in: ctx,
            colors: [srgbHex(0x252D4A), srgbHex(0x131728)],
            locations: [0.0, 1.0],
            start: CGPoint(x: emblemRect.midX, y: emblemRect.maxY),
            end: CGPoint(x: emblemRect.midX, y: emblemRect.minY)
        )
        // Top anodized accent strip
        ctx.setFillColor(accent.cgColor(alpha: 0.92))
        ctx.fill(CGRect(x: emblemRect.minX, y: emblemRect.maxY - 22, width: emblemRect.width, height: 22))
        ctx.restoreGState()

        ctx.addPath(emblemPath)
        ctx.setStrokeColor(accent.cgColor(alpha: 0.72))
        ctx.setLineWidth(3.5)
        ctx.strokePath()

        // Monogram + Year inside collector cartridge
        let monogram = makeMonogram(from: game.title)
        drawCenteredText(
            in: ctx,
            text: monogram,
            center: CGPoint(x: emblemRect.midX, y: emblemRect.midY + 18),
            fontSize: cardH * 0.30,
            color: srgbHex(0xFFFFFF),
            bold: true
        )
        drawCenteredText(
            in: ctx,
            text: "\(game.releaseYear) ARCADE EDITION",
            center: CGPoint(x: emblemRect.midX, y: emblemRect.minY + 42),
            fontSize: max(13, cardH * 0.055),
            color: secondary.cgColor(alpha: 0.95),
            bold: true
        )

        if style == .heroBanner {
            drawEditorialLeftScrim(in: ctx, canvas: canvas, baseColor: 0x070914, maxAlpha: 0.88, fadeEndFraction: 0.56)
        }
    }

    // MARK: - 4. BESPOKE SQUIRCLE FALLBACK GAME ICONS (512x512)

    private static func renderSquircleFallbackIcon(
        in ctx: CGContext,
        pixelSize: Int,
        game: DiscoveredGame?,
        identity: GameVisualIdentity
    ) {
        let s = CGFloat(max(16, pixelSize))
        ctx.saveGState()
        ctx.clear(CGRect(x: 0, y: 0, width: s, height: s))
        ctx.scaleBy(x: s / 1024.0, y: s / 1024.0)

        let iconRect = CGRect(x: 36, y: 36, width: 952, height: 952)
        let squircle = makeSuperellipseSquirclePath(in: iconRect, exponent: 5.0)

        // Ambient HIG drop shadow on transparent canvas
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 28, color: srgbHex(0x000000, alpha: 0.42))
        ctx.addPath(squircle)
        ctx.setFillColor(srgbHex(0x101420))
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(squircle)
        ctx.clip()

        switch identity {
        case .superMario:
            drawLinearGradient(
                in: ctx,
                colors: [srgbHex(0x3B72EE), srgbHex(0x5C94FC), srgbHex(0x7CB0FF)],
                locations: [0.0, 0.55, 1.0],
                start: CGPoint(x: 512, y: iconRect.maxY),
                end: CGPoint(x: 512, y: iconRect.minY)
            )
            drawNESGroundStrip(in: ctx, width: 1024, groundHeight: 220, tileSize: 84)
            drawNESQuestionBlock(in: ctx, rect: CGRect(x: 540, y: 520, width: 224, height: 224), glowing: true)
            drawNESCoin(in: ctx, center: CGPoint(x: 652, y: 824), pixel: 9.0)
            drawNESMarioJumpSprite(in: ctx, origin: CGPoint(x: 242, y: 290), pixel: 16.5)

        case .fireboyWatergirl:
            drawLinearGradient(
                in: ctx,
                colors: [srgbHex(0x0A120B), srgbHex(0x182616), srgbHex(0x0D160E)],
                locations: [0.0, 0.55, 1.0],
                start: CGPoint(x: 512, y: iconRect.maxY),
                end: CGPoint(x: 512, y: iconRect.minY)
            )
            drawTempleMasonryGrid(in: ctx, rect: iconRect, blockWidth: 112, blockHeight: 68, alpha: 0.24)
            drawRadialGlow(
                in: ctx,
                center: CGPoint(x: 332, y: 420),
                innerRadius: 20,
                outerRadius: 340,
                innerColor: srgbHex(0xFF5A14, alpha: 0.68),
                outerColor: srgbHex(0xFF2200, alpha: 0.0)
            )
            drawRadialGlow(
                in: ctx,
                center: CGPoint(x: 692, y: 420),
                innerRadius: 20,
                outerRadius: 340,
                innerColor: srgbHex(0x16C6FF, alpha: 0.68),
                outerColor: srgbHex(0x0048FF, alpha: 0.0)
            )
            drawRadialGlow(
                in: ctx,
                center: CGPoint(x: 512, y: 740),
                innerRadius: 16,
                outerRadius: 220,
                innerColor: srgbHex(0x34F576, alpha: 0.56),
                outerColor: srgbHex(0x108840, alpha: 0.0)
            )
            drawElementalPool(in: ctx, rect: CGRect(x: 90, y: 90, width: 410, height: 118), isFire: true)
            drawElementalPool(in: ctx, rect: CGRect(x: 524, y: 90, width: 410, height: 118), isFire: false)
            drawFireboyCharacter(in: ctx, center: CGPoint(x: 338, y: 404), scale: 1.85)
            drawWatergirlCharacter(in: ctx, center: CGPoint(x: 686, y: 404), scale: 1.85)
            drawTempleFacetedGem(in: ctx, center: CGPoint(x: 512, y: 742), radius: 98, hexPrimary: 0x2AE86B, hexHighlight: 0xC4FFD9)

        case .genericRetro:
            let accent = parseHexColor(game?.accentHex ?? "#FF9F0A", fallback: 0xFF9F0A)
            let secondary = parseHexColor(game?.secondaryAccentHex ?? "#0A84FF", fallback: 0x0A84FF)
            drawLinearGradient(
                in: ctx,
                colors: [srgbHex(0x1E2540), srgbHex(0x0F1324)],
                locations: [0.0, 1.0],
                start: CGPoint(x: 512, y: iconRect.maxY),
                end: CGPoint(x: 512, y: iconRect.minY)
            )
            drawRadialGlow(
                in: ctx,
                center: CGPoint(x: 512, y: 560),
                innerRadius: 30,
                outerRadius: 420,
                innerColor: accent.cgColor(alpha: 0.62),
                outerColor: secondary.cgColor(alpha: 0.0)
            )
            let title = game?.title ?? "OG"
            drawCenteredText(
                in: ctx,
                text: makeMonogram(from: title),
                center: CGPoint(x: 512, y: 512),
                fontSize: 300,
                color: srgbHex(0xFFFFFF),
                bold: true
            )
        }

        ctx.restoreGState()

        // Specular metallic squircle rim
        ctx.addPath(squircle)
        ctx.setStrokeColor(identity == .fireboyWatergirl ? srgbHex(0xC9A852, alpha: 0.88) : srgbHex(0xFFFFFF, alpha: 0.28))
        ctx.setLineWidth(8.0)
        ctx.strokePath()

        ctx.restoreGState()
    }

    // MARK: - NES Pixel Art Primitives (Crisp Integer/Nearest-Neighbor Look)

    private static func drawNESGroundStrip(in ctx: CGContext, width: CGFloat, groundHeight: CGFloat, tileSize: CGFloat) {
        ctx.saveGState()
        ctx.setFillColor(srgbHex(0xC84C0C))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: groundHeight))

        var y: CGFloat = 0
        while y < groundHeight {
            var x: CGFloat = 0
            while x < width {
                let r = CGRect(x: x, y: y, width: tileSize, height: tileSize)
                ctx.setFillColor(srgbHex(0xFCBCB0))
                ctx.fill(CGRect(x: r.minX + 2, y: r.maxY - 6, width: r.width - 6, height: 4))
                ctx.fill(CGRect(x: r.minX + 2, y: r.minY + 4, width: 4, height: r.height - 8))
                ctx.setStrokeColor(srgbHex(0x000000))
                ctx.setLineWidth(3)
                ctx.stroke(r.insetBy(dx: 1.5, dy: 1.5))
                // Characteristic crack line inside ground cobblestone
                ctx.move(to: CGPoint(x: r.minX + r.width * 0.62, y: r.minY + 3))
                ctx.addLine(to: CGPoint(x: r.minX + r.width * 0.62, y: r.maxY - 3))
                ctx.move(to: CGPoint(x: r.minX + 3, y: r.minY + r.height * 0.48))
                ctx.addLine(to: CGPoint(x: r.minX + r.width * 0.62, y: r.minY + r.height * 0.48))
                ctx.strokePath()
                x += tileSize
            }
            y += tileSize
        }
        ctx.restoreGState()
    }

    private static func drawNESQuestionBlock(in ctx: CGContext, rect: CGRect, glowing: Bool) {
        ctx.saveGState()
        if glowing {
            ctx.setShadow(offset: .zero, blur: 18, color: srgbHex(0xFCD868, alpha: 0.65))
        }
        ctx.setFillColor(srgbHex(0xFC9838))
        ctx.fill(rect)
        ctx.setShadow(offset: .zero, blur: 0, color: nil)

        // Top/left warm highlight & bottom/right dark bezel
        let b = max(3, rect.width * 0.07)
        ctx.setFillColor(srgbHex(0xFCE4A0))
        ctx.fill(CGRect(x: rect.minX + b, y: rect.maxY - 2 * b, width: rect.width - 2 * b, height: b))
        ctx.fill(CGRect(x: rect.minX + b, y: rect.minY + b, width: b, height: rect.height - 2 * b))

        ctx.setStrokeColor(srgbHex(0x000000))
        ctx.setLineWidth(b)
        ctx.stroke(rect.insetBy(dx: b * 0.5, dy: b * 0.5))

        // 4 corner rivets
        let rv = max(4, rect.width * 0.08)
        ctx.setFillColor(srgbHex(0x883C00))
        for (rx, ry) in [
            (rect.minX + b * 1.6, rect.minY + b * 1.6),
            (rect.maxX - b * 1.6 - rv, rect.minY + b * 1.6),
            (rect.minX + b * 1.6, rect.maxY - b * 1.6 - rv),
            (rect.maxX - b * 1.6 - rv, rect.maxY - b * 1.6 - rv)
        ] {
            ctx.fill(CGRect(x: rx, y: ry, width: rv, height: rv))
        }

        // Bold pixel '?' glyph with shadow
        drawCenteredText(
            in: ctx,
            text: "?",
            center: CGPoint(x: rect.midX + b * 0.6, y: rect.midY - b * 0.6),
            fontSize: rect.height * 0.58,
            color: srgbHex(0x501800),
            bold: true
        )
        drawCenteredText(
            in: ctx,
            text: "?",
            center: CGPoint(x: rect.midX, y: rect.midY),
            fontSize: rect.height * 0.58,
            color: srgbHex(0xFFF6D6),
            bold: true
        )
        ctx.restoreGState()
    }

    private static func drawNESBrickTile(in ctx: CGContext, rect: CGRect) {
        ctx.saveGState()
        ctx.setFillColor(srgbHex(0xC84C0C))
        ctx.fill(rect)
        ctx.setFillColor(srgbHex(0xFCBCB0))
        ctx.fill(CGRect(x: rect.minX, y: rect.maxY - 5, width: rect.width, height: 5))

        ctx.setStrokeColor(srgbHex(0x000000))
        ctx.setLineWidth(3)
        ctx.stroke(rect.insetBy(dx: 1.5, dy: 1.5))
        for row in 1...3 {
            let y = rect.minY + rect.height * (CGFloat(row) / 4.0)
            ctx.move(to: CGPoint(x: rect.minX, y: y))
            ctx.addLine(to: CGPoint(x: rect.maxX, y: y))
        }
        ctx.move(to: CGPoint(x: rect.midX, y: rect.minY))
        ctx.addLine(to: CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.25))
        ctx.move(to: CGPoint(x: rect.minX + rect.width * 0.25, y: rect.minY + rect.height * 0.25))
        ctx.addLine(to: CGPoint(x: rect.minX + rect.width * 0.25, y: rect.midY))
        ctx.move(to: CGPoint(x: rect.minX + rect.width * 0.75, y: rect.minY + rect.height * 0.25))
        ctx.addLine(to: CGPoint(x: rect.minX + rect.width * 0.75, y: rect.midY))
        ctx.move(to: CGPoint(x: rect.midX, y: rect.midY))
        ctx.addLine(to: CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.75))
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawNESHardBlock(in ctx: CGContext, rect: CGRect) {
        ctx.saveGState()
        ctx.setFillColor(srgbHex(0xC84C0C))
        ctx.fill(rect)
        ctx.setFillColor(srgbHex(0xFCBCB0))
        ctx.fill(CGRect(x: rect.minX + 3, y: rect.maxY - 7, width: rect.width - 6, height: 4))
        ctx.fill(CGRect(x: rect.minX + 3, y: rect.minY + 3, width: 4, height: rect.height - 6))
        ctx.setStrokeColor(srgbHex(0x000000))
        ctx.setLineWidth(3)
        ctx.stroke(rect.insetBy(dx: 1.5, dy: 1.5))
        ctx.restoreGState()
    }

    private static func drawNESCastleStone(in ctx: CGContext, rect: CGRect) {
        ctx.saveGState()
        ctx.setFillColor(srgbHex(0x7C7C7C))
        ctx.fill(rect)
        ctx.setFillColor(srgbHex(0xBCBCBC))
        ctx.fill(CGRect(x: rect.minX + 2, y: rect.maxY - 6, width: rect.width - 4, height: 4))
        ctx.setStrokeColor(srgbHex(0x1C1C22))
        ctx.setLineWidth(3)
        ctx.stroke(rect.insetBy(dx: 1.5, dy: 1.5))
        ctx.move(to: CGPoint(x: rect.minX, y: rect.midY))
        ctx.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        ctx.move(to: CGPoint(x: rect.midX, y: rect.minY))
        ctx.addLine(to: CGPoint(x: rect.midX, y: rect.midY))
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawNESWarpPipe(in ctx: CGContext, x: CGFloat, groundY: CGFloat, width: CGFloat, height: CGFloat) {
        ctx.saveGState()
        let lipH = min(44, height * 0.28)
        let bodyW = width * 0.84
        let bodyX = x + (width - bodyW) * 0.5
        let bodyRect = CGRect(x: bodyX, y: groundY, width: bodyW, height: height - lipH)
        let lipRect = CGRect(x: x, y: groundY + height - lipH, width: width, height: lipH)

        for r in [bodyRect, lipRect] {
            ctx.setFillColor(srgbHex(0x00A800))
            ctx.fill(r)
            ctx.setFillColor(srgbHex(0x80D010))
            ctx.fill(CGRect(x: r.minX + r.width * 0.14, y: r.minY, width: r.width * 0.22, height: r.height))
            ctx.setFillColor(srgbHex(0x006800))
            ctx.fill(CGRect(x: r.maxX - r.width * 0.20, y: r.minY, width: r.width * 0.16, height: r.height))
            ctx.setStrokeColor(srgbHex(0x000000))
            ctx.setLineWidth(4)
            ctx.stroke(r.insetBy(dx: 2, dy: 2))
        }
        ctx.restoreGState()
    }

    private static func drawNESFlagpole(in ctx: CGContext, baseX: CGFloat, groundY: CGFloat, poleHeight: CGFloat) {
        ctx.saveGState()
        let baseBlock: CGFloat = 46
        drawNESHardBlock(in: ctx, rect: CGRect(x: baseX - baseBlock * 0.5, y: groundY, width: baseBlock, height: baseBlock))
        ctx.setFillColor(srgbHex(0x80D010))
        ctx.fill(CGRect(x: baseX - 5, y: groundY + baseBlock, width: 10, height: poleHeight))
        ctx.setFillColor(srgbHex(0x00A800))
        ctx.fillEllipse(in: CGRect(x: baseX - 16, y: groundY + baseBlock + poleHeight - 8, width: 32, height: 32))

        // White/green triangular pennant flag near top
        let flagTopY = groundY + baseBlock + poleHeight - 18
        let flag = CGMutablePath()
        flag.move(to: CGPoint(x: baseX - 5, y: flagTopY))
        flag.addLine(to: CGPoint(x: baseX - 78, y: flagTopY - 26))
        flag.addLine(to: CGPoint(x: baseX - 5, y: flagTopY - 52))
        flag.closeSubpath()
        ctx.addPath(flag)
        ctx.setFillColor(srgbHex(0xFCFCF8))
        ctx.fillPath()
        ctx.restoreGState()
    }

    private static func drawNESHill(in ctx: CGContext, baseCenterX: CGFloat, baseY: CGFloat, width: CGFloat, height: CGFloat) {
        ctx.saveGState()
        let p = CGMutablePath()
        p.move(to: CGPoint(x: baseCenterX - width * 0.5, y: baseY))
        p.addQuadCurve(
            to: CGPoint(x: baseCenterX + width * 0.5, y: baseY),
            control: CGPoint(x: baseCenterX, y: baseY + height * 1.75)
        )
        p.closeSubpath()
        ctx.addPath(p)
        ctx.setFillColor(srgbHex(0x00A800))
        ctx.fillPath()
        ctx.addPath(p)
        ctx.setStrokeColor(srgbHex(0x000000, alpha: 0.78))
        ctx.setLineWidth(4)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawNESBush(in ctx: CGContext, origin: CGPoint, pixel: CGFloat) {
        ctx.saveGState()
        ctx.setFillColor(srgbHex(0x80D010))
        ctx.fillEllipse(in: CGRect(x: origin.x, y: origin.y - pixel * 2, width: pixel * 14, height: pixel * 9))
        ctx.fillEllipse(in: CGRect(x: origin.x + pixel * 8, y: origin.y - pixel * 2, width: pixel * 16, height: pixel * 12))
        ctx.fillEllipse(in: CGRect(x: origin.x + pixel * 18, y: origin.y - pixel * 2, width: pixel * 14, height: pixel * 9))
        ctx.restoreGState()
    }

    private static func drawNESCloud(in ctx: CGContext, origin: CGPoint, pixel: CGFloat) {
        ctx.saveGState()
        ctx.setFillColor(srgbHex(0xFCFCF8, alpha: 0.95))
        ctx.fillEllipse(in: CGRect(x: origin.x, y: origin.y, width: pixel * 12, height: pixel * 9))
        ctx.fillEllipse(in: CGRect(x: origin.x + pixel * 7, y: origin.y + pixel * 2, width: pixel * 14, height: pixel * 12))
        ctx.fillEllipse(in: CGRect(x: origin.x + pixel * 16, y: origin.y, width: pixel * 12, height: pixel * 9))
        ctx.fill(CGRect(x: origin.x + pixel * 4, y: origin.y, width: pixel * 20, height: pixel * 6))
        ctx.restoreGState()
    }

    private static func drawNESCoin(in ctx: CGContext, center: CGPoint, pixel: CGFloat) {
        ctx.saveGState()
        let w = pixel * 6
        let h = pixel * 10
        let r = CGRect(x: center.x - w * 0.5, y: center.y - h * 0.5, width: w, height: h)
        ctx.setFillColor(srgbHex(0xFC9838))
        ctx.fillEllipse(in: r)
        ctx.setFillColor(srgbHex(0xFCE4A0))
        ctx.fillEllipse(in: r.insetBy(dx: pixel * 1.1, dy: pixel * 1.4))
        ctx.setStrokeColor(srgbHex(0x000000))
        ctx.setLineWidth(max(2, pixel * 0.6))
        ctx.strokeEllipse(in: r)
        ctx.restoreGState()
    }

    private static func drawNESSuperMushroom(in ctx: CGContext, origin: CGPoint, pixel: CGFloat) {
        let rows: [String] = [
            "....KKKKKKKK....",
            "..KKRRRRRRRRKK..",
            ".KRRRWWWWWRRRRK.",
            ".KRRWWWWWWWRRRK.",
            "KRRRWWWWWWWRWWWK",
            "KRRRRWWWWWRWWWWK",
            "KWWWRRRRRRRWWWWK",
            "KWWWWRRRRRRWWWWK",
            "KKKKSSSSSSSSKKKK",
            "..KKSSKSSKSSKK..",
            "..KKSSKSSKSSKK..",
            "..KKSSSSSSSSKK..",
            "...KKKKKKKKKK..."
        ]
        let palette: [Character: UInt32] = [
            "K": 0x000000,
            "R": 0xD82800,
            "W": 0xFCFCF8,
            "S": 0xFC9838
        ]
        drawPixelSprite(in: ctx, rows: rows, palette: palette, origin: origin, pixel: pixel)
    }

    private static func drawNESGoomba(in ctx: CGContext, origin: CGPoint, pixel: CGFloat) {
        let rows: [String] = [
            "......KKKK......",
            "....KKKKKKKK....",
            "...KKKKKKKKKK...",
            "..KKWWKKKKWWKK..",
            ".KKKWKWWWWKWKKK.",
            ".KKKWWKKKKWWKKK.",
            "KKKKKKKKKKKKKKKK",
            ".KKKKSSSSSSKKKK.",
            "...KSSSSSSSSK...",
            "...KSSSSSSSSK...",
            "..KKKKSSSSKKKK..",
            ".KKKKK....KKKKK."
        ]
        let palette: [Character: UInt32] = [
            "K": 0x9C4A00,
            "W": 0xFCFCF8,
            "S": 0xFCE4A0
        ]
        drawPixelSprite(in: ctx, rows: rows, palette: palette, origin: origin, pixel: pixel)
    }

    private static func drawNESMarioJumpSprite(
        in ctx: CGContext,
        origin: CGPoint,
        pixel: CGFloat,
        fireFlowerPalette: Bool = false
    ) {
        // 16x16 Authentic NES Jumping Mario (row 0 = hat & raised fist at top, row 15 = boots at bottom)
        let rows: [String] = [
            ".............SSS",
            ".....RRRRR...SSS",
            "....RRRRRRRRRSSS",
            "....HHHSSKSRRR..",
            "...HSHSSSKSSSR..",
            "...HSHHSSKKKSS..",
            "...HHSSSSHHHH...",
            ".....RRRRBRRR...",
            "..SSRRRRRBRRBB..",
            ".SSSRRRRRBBBBBB.",
            ".SS..RBRBYBBYBB.",
            ".....BBBBBBBBBB.",
            "....BBBBBBBBHH..",
            "...HHH....HHH...",
            "..HHH......HHH..",
            "................"
        ]
        let palette: [Character: UInt32] = fireFlowerPalette
            ? [
                "R": 0xFCFCF8, // Fire white cap/tunic
                "B": 0xD82800, // Fire red overalls
                "S": 0xFC9838,
                "H": 0xAC7C00,
                "Y": 0xFCE4A0,
                "K": 0x000000
            ]
            : [
                "R": 0xD82800, // Classic Mario red
                "B": 0x2038EC, // Overalls royal blue
                "S": 0xFC9838, // Warm NES skin
                "H": 0x885800, // Hair & boots brown
                "Y": 0xFCD868, // Gold buttons
                "K": 0x000000
            ]

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -pixel * 0.9), blur: pixel * 1.4, color: srgbHex(0x000000, alpha: 0.38))
        drawPixelSprite(in: ctx, rows: rows, palette: palette, origin: origin, pixel: pixel)
        ctx.restoreGState()
    }

    private static func drawNESBowserSilhouette(in ctx: CGContext, origin: CGPoint, pixel: CGFloat) {
        let rows: [String] = [
            "..WW..RRRR..WW..",
            ".WWWRRRRRRRRWWW.",
            "..GGGGGGGGGGGG..",
            ".GGWWKGGGGGGGG..",
            "GGGWWKGGGGGGGGKK",
            "GGGGGGGGSSSSSSSS",
            ".GGGGSSSSSSSSGGG",
            "..GGGGGGGGGGGGWW",
            "..GGGGSSSSSSSSGG",
            "...GGGSSSSSSSSGG",
            "..GGGGGGGGGGGG..",
            ".GGGG..GGGG.....",
            ".WWWW..WWWW....."
        ]
        let palette: [Character: UInt32] = [
            "G": 0x00A800,
            "R": 0xD82800,
            "S": 0xFC9838,
            "W": 0xFCFCF8,
            "K": 0x000000
        ]
        drawPixelSprite(in: ctx, rows: rows, palette: palette, origin: origin, pixel: pixel)
    }

    private static func drawPixelSprite(
        in ctx: CGContext,
        rows: [String],
        palette: [Character: UInt32],
        origin: CGPoint,
        pixel: CGFloat
    ) {
        ctx.saveGState()
        ctx.setShouldAntialias(false)
        let totalRows = rows.count
        for (rowIdx, line) in rows.enumerated() {
            let py = origin.y + CGFloat(totalRows - 1 - rowIdx) * pixel
            for (colIdx, ch) in line.enumerated() {
                guard let hex = palette[ch] else { continue }
                let px = origin.x + CGFloat(colIdx) * pixel
                ctx.setFillColor(srgbHex(hex))
                ctx.fill(CGRect(x: px, y: py, width: ceil(pixel), height: ceil(pixel)))
            }
        }
        ctx.restoreGState()
    }

    // MARK: - Forest Temple Procedural Art Primitives

    private static func drawTempleMasonryGrid(
        in ctx: CGContext,
        rect: CGRect,
        blockWidth: CGFloat,
        blockHeight: CGFloat,
        alpha: CGFloat
    ) {
        ctx.saveGState()
        ctx.setStrokeColor(srgbHex(0x30452B, alpha: alpha))
        ctx.setLineWidth(1.6)
        var row = 0
        var y = rect.minY
        while y <= rect.maxY {
            ctx.move(to: CGPoint(x: rect.minX, y: y))
            ctx.addLine(to: CGPoint(x: rect.maxX, y: y))
            let offset = (row % 2 == 0) ? CGFloat(0) : blockWidth * 0.5
            var x = rect.minX + offset
            while x <= rect.maxX {
                ctx.move(to: CGPoint(x: x, y: y))
                ctx.addLine(to: CGPoint(x: x, y: min(rect.maxY, y + blockHeight)))
                x += blockWidth
            }
            y += blockHeight
            row += 1
        }
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawTempleConcentricArch(in ctx: CGContext, center: CGPoint, maxRadius: CGFloat) {
        ctx.saveGState()
        ctx.setStrokeColor(srgbHex(0xB89B4C, alpha: 0.16))
        ctx.setLineWidth(3)
        for r in stride(from: maxRadius * 0.38, through: maxRadius, by: maxRadius * 0.18) {
            ctx.addArc(center: center, radius: r, startAngle: 0, endAngle: .pi, clockwise: false)
            ctx.strokePath()
        }
        ctx.restoreGState()
    }

    private static func drawTempleVine(in ctx: CGContext, topX: CGFloat, topY: CGFloat, length: CGFloat) {
        ctx.saveGState()
        let p = CGMutablePath()
        p.move(to: CGPoint(x: topX, y: topY))
        p.addCurve(
            to: CGPoint(x: topX + 8, y: topY - length),
            control1: CGPoint(x: topX - 18, y: topY - length * 0.36),
            control2: CGPoint(x: topX + 20, y: topY - length * 0.72)
        )
        ctx.addPath(p)
        ctx.setStrokeColor(srgbHex(0x2D7A36, alpha: 0.78))
        ctx.setLineWidth(4.5)
        ctx.strokePath()

        ctx.setFillColor(srgbHex(0x48B852, alpha: 0.85))
        for step in 1...3 {
            let ly = topY - length * (CGFloat(step) / 3.6)
            ctx.fillEllipse(in: CGRect(x: topX - 10, y: ly, width: 14, height: 8))
            ctx.fillEllipse(in: CGRect(x: topX + 2, y: ly - 10, width: 14, height: 8))
        }
        ctx.restoreGState()
    }

    private static func drawElementalPool(in ctx: CGContext, rect: CGRect, isFire: Bool) {
        ctx.saveGState()
        let deep = isFire ? srgbHex(0xB81D00) : srgbHex(0x005CE6)
        let bright = isFire ? srgbHex(0xFFB41E) : srgbHex(0x66EEFF)
        drawLinearGradient(
            in: ctx,
            colors: [bright, deep],
            locations: [0.0, 1.0],
            start: CGPoint(x: rect.midX, y: rect.maxY),
            end: CGPoint(x: rect.midX, y: rect.minY)
        )
        ctx.setFillColor(isFire ? srgbHex(0xFFF099, alpha: 0.85) : srgbHex(0xD8FBFF, alpha: 0.85))
        ctx.fill(CGRect(x: rect.minX, y: rect.maxY - 6, width: rect.width, height: 6))
        ctx.restoreGState()
    }

    private static func drawTempleWallTorch(in ctx: CGContext, base: CGPoint) {
        ctx.saveGState()
        drawRadialGlow(
            in: ctx,
            center: CGPoint(x: base.x, y: base.y + 28),
            innerRadius: 6,
            outerRadius: 96,
            innerColor: srgbHex(0xFFB028, alpha: 0.55),
            outerColor: srgbHex(0xFF5000, alpha: 0.0)
        )
        ctx.setFillColor(srgbHex(0x5E4226))
        ctx.fill(CGRect(x: base.x - 6, y: base.y - 26, width: 12, height: 34))
        ctx.setFillColor(srgbHex(0xFF6B14))
        ctx.fillEllipse(in: CGRect(x: base.x - 14, y: base.y + 8, width: 28, height: 38))
        ctx.setFillColor(srgbHex(0xFFE47A))
        ctx.fillEllipse(in: CGRect(x: base.x - 7, y: base.y + 12, width: 14, height: 22))
        ctx.restoreGState()
    }

    private static func drawTempleRuneDoor(in ctx: CGContext, rect: CGRect, isFire: Bool) {
        ctx.saveGState()
        let doorPath = CGPath(roundedRect: rect, cornerWidth: rect.width * 0.42, cornerHeight: rect.width * 0.42, transform: nil)
        ctx.addPath(doorPath)
        ctx.setFillColor(srgbHex(0x1B2618))
        ctx.fillPath()
        ctx.addPath(doorPath)
        ctx.setStrokeColor(isFire ? srgbHex(0xFF6B24, alpha: 0.85) : srgbHex(0x28C8FF, alpha: 0.85))
        ctx.setLineWidth(4)
        ctx.strokePath()

        ctx.setFillColor(isFire ? srgbHex(0xFF4B14, alpha: 0.55) : srgbHex(0x14B8FF, alpha: 0.55))
        ctx.fillEllipse(in: rect.insetBy(dx: rect.width * 0.28, dy: rect.height * 0.32))
        ctx.restoreGState()
    }

    private static func drawFireboyCharacter(in ctx: CGContext, center: CGPoint, scale: CGFloat) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.scaleBy(x: scale, y: scale)

        ctx.setShadow(offset: .zero, blur: 24, color: srgbHex(0xFF5E0E, alpha: 0.85))

        // Agile torso & limbs
        ctx.setStrokeColor(srgbHex(0xFF4500))
        ctx.setLineWidth(14)
        ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: 0, y: -6))
        ctx.addLine(to: CGPoint(x: 0, y: -48))
        ctx.move(to: CGPoint(x: -26, y: -18))
        ctx.addLine(to: CGPoint(x: 28, y: -10))
        ctx.move(to: CGPoint(x: 0, y: -48))
        ctx.addLine(to: CGPoint(x: -22, y: -82))
        ctx.move(to: CGPoint(x: 0, y: -48))
        ctx.addLine(to: CGPoint(x: 24, y: -78))
        ctx.strokePath()

        // Flame-crowned head silhouette
        let head = CGMutablePath()
        head.move(to: CGPoint(x: -36, y: 12))
        head.addQuadCurve(to: CGPoint(x: -24, y: 68), control: CGPoint(x: -44, y: 44))
        head.addQuadCurve(to: CGPoint(x: -6, y: 46), control: CGPoint(x: -14, y: 54))
        head.addQuadCurve(to: CGPoint(x: 4, y: 88), control: CGPoint(x: -4, y: 74))
        head.addQuadCurve(to: CGPoint(x: 18, y: 48), control: CGPoint(x: 16, y: 68))
        head.addQuadCurve(to: CGPoint(x: 34, y: 66), control: CGPoint(x: 28, y: 62))
        head.addQuadCurve(to: CGPoint(x: 36, y: 12), control: CGPoint(x: 44, y: 38))
        head.addArc(center: CGPoint(x: 0, y: 12), radius: 36, startAngle: 0, endAngle: .pi, clockwise: true)
        head.closeSubpath()

        ctx.addPath(head)
        ctx.setFillColor(srgbHex(0xFF4B0A))
        ctx.fillPath()

        // Inner golden flame core
        ctx.setShadow(offset: .zero, blur: 0, color: nil)
        ctx.setFillColor(srgbHex(0xFFBE2E))
        ctx.fillEllipse(in: CGRect(x: -24, y: -12, width: 48, height: 52))

        // Expressive glowing eyes
        ctx.setFillColor(srgbHex(0xFFFBE6))
        ctx.fillEllipse(in: CGRect(x: -18, y: 6, width: 14, height: 18))
        ctx.fillEllipse(in: CGRect(x: 6, y: 6, width: 14, height: 18))
        ctx.setFillColor(srgbHex(0x2B0A00))
        ctx.fillEllipse(in: CGRect(x: -12, y: 10, width: 6, height: 8))
        ctx.fillEllipse(in: CGRect(x: 10, y: 10, width: 6, height: 8))

        ctx.restoreGState()
    }

    private static func drawWatergirlCharacter(in ctx: CGContext, center: CGPoint, scale: CGFloat) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.scaleBy(x: scale, y: scale)

        ctx.setShadow(offset: .zero, blur: 24, color: srgbHex(0x0EC4FF, alpha: 0.85))

        // Flowing water-droplet ponytail crest
        let crest = CGMutablePath()
        crest.move(to: CGPoint(x: 8, y: 36))
        crest.addCurve(
            to: CGPoint(x: 52, y: 58),
            control1: CGPoint(x: 20, y: 68),
            control2: CGPoint(x: 42, y: 74)
        )
        crest.addCurve(
            to: CGPoint(x: 24, y: 10),
            control1: CGPoint(x: 56, y: 34),
            control2: CGPoint(x: 42, y: 16)
        )
        crest.closeSubpath()
        ctx.addPath(crest)
        ctx.setFillColor(srgbHex(0x16B8FF))
        ctx.fillPath()

        // Graceful torso & limbs
        ctx.setStrokeColor(srgbHex(0x16B8FF))
        ctx.setLineWidth(13)
        ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: 0, y: -6))
        ctx.addLine(to: CGPoint(x: 0, y: -48))
        ctx.move(to: CGPoint(x: -26, y: -12))
        ctx.addLine(to: CGPoint(x: 24, y: -20))
        ctx.move(to: CGPoint(x: 0, y: -48))
        ctx.addLine(to: CGPoint(x: -20, y: -80))
        ctx.move(to: CGPoint(x: 0, y: -48))
        ctx.addLine(to: CGPoint(x: 22, y: -80))
        ctx.strokePath()

        // Teardrop crystal head
        let head = CGMutablePath()
        head.move(to: CGPoint(x: 0, y: 66))
        head.addCurve(
            to: CGPoint(x: -36, y: 10),
            control1: CGPoint(x: -22, y: 50),
            control2: CGPoint(x: -36, y: 30)
        )
        head.addArc(center: CGPoint(x: 0, y: 10), radius: 36, startAngle: .pi, endAngle: 0, clockwise: false)
        head.addCurve(
            to: CGPoint(x: 0, y: 66),
            control1: CGPoint(x: 36, y: 30),
            control2: CGPoint(x: 22, y: 50)
        )
        head.closeSubpath()

        ctx.addPath(head)
        ctx.setFillColor(srgbHex(0x1EC8FF))
        ctx.fillPath()

        ctx.setShadow(offset: .zero, blur: 0, color: nil)
        ctx.setFillColor(srgbHex(0x9EF0FF))
        ctx.fillEllipse(in: CGRect(x: -22, y: -10, width: 44, height: 48))

        ctx.setFillColor(srgbHex(0xFFFFFF))
        ctx.fillEllipse(in: CGRect(x: -18, y: 6, width: 14, height: 18))
        ctx.fillEllipse(in: CGRect(x: 4, y: 6, width: 14, height: 18))
        ctx.setFillColor(srgbHex(0x00284D))
        ctx.fillEllipse(in: CGRect(x: -14, y: 10, width: 6, height: 8))
        ctx.fillEllipse(in: CGRect(x: 6, y: 10, width: 6, height: 8))

        ctx.restoreGState()
    }

    private static func drawTempleFacetedGem(
        in ctx: CGContext,
        center: CGPoint,
        radius: CGFloat,
        hexPrimary: UInt32,
        hexHighlight: UInt32
    ) {
        ctx.saveGState()
        ctx.setShadow(offset: .zero, blur: radius * 0.45, color: srgbHex(hexPrimary, alpha: 0.78))

        let outer = CGMutablePath()
        let pts: [CGPoint] = [
            CGPoint(x: center.x, y: center.y + radius),
            CGPoint(x: center.x + radius * 0.82, y: center.y + radius * 0.24),
            CGPoint(x: center.x + radius * 0.54, y: center.y - radius * 0.88),
            CGPoint(x: center.x - radius * 0.54, y: center.y - radius * 0.88),
            CGPoint(x: center.x - radius * 0.82, y: center.y + radius * 0.24)
        ]
        if let first = pts.first {
            outer.move(to: first)
            for p in pts.dropFirst() { outer.addLine(to: p) }
            outer.closeSubpath()
        }

        ctx.addPath(outer)
        ctx.setFillColor(srgbHex(hexPrimary))
        ctx.fillPath()

        ctx.setShadow(offset: .zero, blur: 0, color: nil)
        let inner = CGMutablePath()
        inner.move(to: CGPoint(x: center.x, y: center.y + radius * 0.62))
        inner.addLine(to: CGPoint(x: center.x + radius * 0.44, y: center.y + radius * 0.14))
        inner.addLine(to: CGPoint(x: center.x, y: center.y - radius * 0.48))
        inner.addLine(to: CGPoint(x: center.x - radius * 0.44, y: center.y + radius * 0.14))
        inner.closeSubpath()
        ctx.addPath(inner)
        ctx.setFillColor(srgbHex(hexHighlight, alpha: 0.86))
        ctx.fillPath()

        ctx.addPath(outer)
        ctx.setStrokeColor(srgbHex(0xFFFFFF, alpha: 0.72))
        ctx.setLineWidth(max(1.5, radius * 0.06))
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawTempleDAGNode(in ctx: CGContext, center: CGPoint, radius: CGFloat, kind: Int, label: String) {
        ctx.saveGState()
        let sides = (kind == 1) ? 3 : ((kind == 2) ? 4 : 6)
        let rotOffset: CGFloat = (kind == 1) ? (.pi * 0.5) : ((kind == 2) ? (.pi * 0.5) : 0.0)
        let p = CGMutablePath()
        for i in 0..<sides {
            let a = rotOffset + (CGFloat(i) / CGFloat(sides)) * (.pi * 2.0)
            let pt = CGPoint(x: center.x + cos(a) * radius, y: center.y + sin(a) * radius)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()

        let fillHex: UInt32 = (kind == 2) ? 0x1F5C36 : ((kind == 1) ? 0x4A3818 : 0x263822)
        let strokeHex: UInt32 = (kind == 2) ? 0x38F27E : 0xE2BD5A
        ctx.setShadow(offset: .zero, blur: 12, color: srgbHex(strokeHex, alpha: 0.45))
        ctx.addPath(p)
        ctx.setFillColor(srgbHex(fillHex))
        ctx.fillPath()
        ctx.setShadow(offset: .zero, blur: 0, color: nil)
        ctx.addPath(p)
        ctx.setStrokeColor(srgbHex(strokeHex))
        ctx.setLineWidth(3)
        ctx.strokePath()

        drawCenteredText(in: ctx, text: label, center: center, fontSize: radius * 0.62, color: srgbHex(0xFFF6D6), bold: true)
        ctx.restoreGState()
    }

    // MARK: - Shared CoreGraphics & CoreText Utilities

    private struct RGBAColor {
        let r: CGFloat
        let g: CGFloat
        let b: CGFloat

        func cgColor(alpha: CGFloat = 1.0) -> CGColor {
            CGColor(srgbRed: r, green: g, blue: b, alpha: alpha)
        }
    }

    private static func srgbHex(_ hex: UInt32, alpha: CGFloat = 1.0) -> CGColor {
        let r = CGFloat((hex >> 16) & 0xFF) / 255.0
        let g = CGFloat((hex >> 8) & 0xFF) / 255.0
        let b = CGFloat(hex & 0xFF) / 255.0
        return CGColor(srgbRed: r, green: g, blue: b, alpha: alpha)
    }

    private static func parseHexColor(_ raw: String, fallback: UInt32) -> RGBAColor {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("#") {
            cleaned.removeFirst()
        } else if cleaned.lowercased().hasPrefix("0x") {
            cleaned = String(cleaned.dropFirst(2))
        }

        let hexVal: UInt64
        if cleaned.count == 6, let parsed = UInt64(cleaned, radix: 16) {
            hexVal = parsed
        } else if cleaned.count == 8, let parsed = UInt64(cleaned.prefix(6), radix: 16) {
            hexVal = parsed
        } else {
            hexVal = UInt64(fallback)
        }

        return RGBAColor(
            r: CGFloat((hexVal >> 16) & 0xFF) / 255.0,
            g: CGFloat((hexVal >> 8) & 0xFF) / 255.0,
            b: CGFloat(hexVal & 0xFF) / 255.0
        )
    }

    private static func drawEditorialLeftScrim(
        in ctx: CGContext,
        canvas: CGRect,
        baseColor: UInt32,
        maxAlpha: CGFloat,
        fadeEndFraction: CGFloat
    ) {
        drawLinearGradient(
            in: ctx,
            colors: [
                srgbHex(baseColor, alpha: maxAlpha),
                srgbHex(baseColor, alpha: maxAlpha * 0.78),
                srgbHex(baseColor, alpha: maxAlpha * 0.30),
                srgbHex(baseColor, alpha: 0.0)
            ],
            locations: [0.0, 0.36, 0.72, 1.0],
            start: CGPoint(x: 0, y: canvas.midY),
            end: CGPoint(x: canvas.width * fadeEndFraction, y: canvas.midY)
        )
    }

    private static func drawLinearGradient(
        in ctx: CGContext,
        colors: [CGColor],
        locations: [CGFloat],
        start: CGPoint,
        end: CGPoint
    ) {
        let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let gradient = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: locations) else {
            return
        }
        ctx.drawLinearGradient(gradient, start: start, end: end, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }

    private static func drawRadialGlow(
        in ctx: CGContext,
        center: CGPoint,
        innerRadius: CGFloat,
        outerRadius: CGFloat,
        innerColor: CGColor,
        outerColor: CGColor
    ) {
        let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let locs: [CGFloat] = [0.0, 1.0]
        guard let grad = CGGradient(colorsSpace: space, colors: [innerColor, outerColor] as CFArray, locations: locs) else {
            return
        }
        ctx.drawRadialGradient(
            grad,
            startCenter: center,
            startRadius: innerRadius,
            endCenter: center,
            endRadius: outerRadius,
            options: [.drawsBeforeStartLocation]
        )
    }

    private static func makeSuperellipseSquirclePath(in rect: CGRect, exponent: CGFloat = 5.0, steps: Int = 360) -> CGPath {
        let path = CGMutablePath()
        let cx = rect.midX
        let cy = rect.midY
        let rx = rect.width * 0.5
        let ry = rect.height * 0.5
        let power = 2.0 / max(2.0, exponent)

        for i in 0..<steps {
            let theta = (CGFloat(i) / CGFloat(steps)) * (.pi * 2.0)
            let ct = cos(theta)
            let st = sin(theta)
            let x = cx + rx * copysign(pow(abs(ct), power), ct)
            let y = cy + ry * copysign(pow(abs(st), power), st)
            if i == 0 {
                path.move(to: CGPoint(x: x, y: y))
            } else {
                path.addLine(to: CGPoint(x: x, y: y))
            }
        }
        path.closeSubpath()
        return path
    }

    private static func drawStyledText(
        in ctx: CGContext,
        text: String,
        position: CGPoint,
        fontSize: CGFloat,
        color: CGColor,
        bold: Bool,
        monospaced: Bool
    ) {
        let fontName: String
        if monospaced {
            fontName = bold ? "Menlo-Bold" : "Menlo-Regular"
        } else {
            fontName = bold ? "AvenirNext-Heavy" : "AvenirNext-Medium"
        }
        let ctFont = CTFontCreateWithName(fontName as CFString, fontSize, nil)
        let attrs: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): ctFont,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): color
        ]
        let attrStr = NSAttributedString(string: text, attributes: attrs)
        let line = CTLineCreateWithAttributedString(attrStr)
        ctx.saveGState()
        ctx.textMatrix = .identity
        ctx.textPosition = position
        CTLineDraw(line, ctx)
        ctx.restoreGState()
    }

    private static func drawCenteredText(
        in ctx: CGContext,
        text: String,
        center: CGPoint,
        fontSize: CGFloat,
        color: CGColor,
        bold: Bool
    ) {
        let fontName = bold ? "AvenirNext-Heavy" : "AvenirNext-DemiBold"
        let ctFont = CTFontCreateWithName(fontName as CFString, fontSize, nil)
        let attrs: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): ctFont,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): color
        ]
        let attrStr = NSAttributedString(string: text, attributes: attrs)
        let line = CTLineCreateWithAttributedString(attrStr)
        var ascent: CGFloat = 0
        var descent: CGFloat = 0
        var leading: CGFloat = 0
        let width = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))
        let x = center.x - width * 0.5
        let y = center.y - (ascent - descent) * 0.5

        ctx.saveGState()
        ctx.textMatrix = .identity
        ctx.textPosition = CGPoint(x: x, y: y)
        CTLineDraw(line, ctx)
        ctx.restoreGState()
    }

    private static func makeMonogram(from title: String) -> String {
        let words = title
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
        if words.count >= 2 {
            let first = words[0].prefix(1)
            let second = words[1].prefix(1)
            return "\(first)\(second)".uppercased()
        }
        let compact = words.first ?? "OG"
        return String(compact.prefix(2)).uppercased()
    }

    private static func fnv1a64(_ text: String) -> UInt64 {
        var hash: UInt64 = 14695981039346656037
        for b in text.utf8 {
            hash ^= UInt64(b)
            hash &*= 1099511628211
        }
        return hash
    }
}
