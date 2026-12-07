import Foundation
import CoreGraphics
import ImageIO

public struct ReanimKeyframe: Sendable {
    public var x: CGFloat
    public var y: CGFloat
    public var sx: CGFloat
    public var sy: CGFloat
    public var kx: CGFloat
    public var ky: CGFloat
    public var frame: Int
    public var alpha: CGFloat
    public var imageKey: String?
}

public struct ReanimTrack: Sendable {
    public var name: String
    public var frames: [ReanimKeyframe]
}

public struct ReanimDefinition: Sendable {
    public var fps: Double
    public var tracks: [ReanimTrack]

    public func layerSpan(named layerName: String) -> (start: Int, count: Int)? {
        guard let track = tracks.first(where: { $0.name.caseInsensitiveCompare(layerName) == .orderedSame }) else {
            return nil
        }
        var start: Int?
        var last: Int?
        for (i, f) in track.frames.enumerated() where f.frame >= 0 {
            if start == nil { start = i }
            last = i
        }
        guard let s = start, let l = last, l >= s else { return nil }
        return (s, l - s + 1)
    }
}

public final class PopCapPakLoader: @unchecked Sendable {
    public static let shared = PopCapPakLoader()

    private let lock = NSLock()
    private var rawFiles: [String: Data] = [:] // lowercased normalized path -> decrypted bytes
    private var reanimImageLookup: [String: String] = [:] // IMAGE_REANIM_XXX lowercased -> pak key
    private var imageCache: [String: CGImage] = [:]
    private var reanimCache: [String: ReanimDefinition] = [:]
    public private(set) var loadedPakPath: String?

    public static let candidatePakPaths: [String] = {
        var list: [String] = []
        if let envPak = ProcessInfo.processInfo.environment["PVZ_HYBRID_PAK_PATH"], !envPak.isEmpty {
            list.append(envPak)
        }
        if let bundled = Bundle.main.path(forResource: "hybrid_visuals", ofType: "pak") {
            list.append(bundled)
        }
        let execURL = URL(fileURLWithPath: CommandLine.arguments.first ?? "")
        let appRes = execURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Resources/hybrid_visuals.pak").path
        list.append(appRes)
        list.append("/Applications/PvZ Hybrid.app/Contents/Resources/hybrid_visuals.pak")
        list.append("/Users/djf/develop/CS/Aexus-Game/plants-vs-zombies/assets_orig/main.pak")
        return list
    }()

    private init() {
        loadPakIfNeeded()
    }

    private func loadPakIfNeeded() {
        guard rawFiles.isEmpty else { return }
        for path in Self.candidatePakPaths {
            guard FileManager.default.isReadableFile(atPath: path),
                  let encrypted = try? Data(contentsOf: URL(fileURLWithPath: path), options: .mappedIfSafe),
                  encrypted.count > 32 else {
                continue
            }
            if parsePakArchive(encrypted, sourcePath: path) {
                loadedPakPath = path
                break
            }
        }
    }

    private func parsePakArchive(_ data: Data, sourcePath: String) -> Bool {
        let count = data.count
        var decrypted = [UInt8](repeating: 0, count: count)
        data.withUnsafeBytes { ptr in
            guard let base = ptr.bindMemory(to: UInt8.self).baseAddress else { return }
            // Check whether already unencrypted custom pak (magic 0xBAC04AC0) or XOR 0xF7 PopCap pak
            let b0 = base[0]
            let xorByte: UInt8 = (b0 == 0xC0) ? 0x00 : 0xF7
            for i in 0..<count {
                decrypted[i] = base[i] ^ xorByte
            }
        }

        guard count >= 9 else { return false }
        let magic = UInt32(decrypted[0]) | (UInt32(decrypted[1]) << 8) | (UInt32(decrypted[2]) << 16) | (UInt32(decrypted[3]) << 24)
        guard magic == 0xBAC04AC0 else { return false }

        var pos = 8
        var entries: [(String, Int)] = []
        entries.reserveCapacity(3200)

        while pos < count {
            let flag = decrypted[pos]
            pos += 1
            if flag != 0 { break }
            guard pos < count else { return false }
            let nlen = Int(decrypted[pos])
            pos += 1
            guard pos + nlen + 12 <= count else { return false }
            let nameBytes = decrypted[pos..<(pos + nlen)]
            let rawName = String(decoding: nameBytes, as: UTF8.self)
                .replacingOccurrences(of: "\\", with: "/")
                .lowercased()
            pos += nlen

            let s0 = Int(decrypted[pos])
            let s1 = Int(decrypted[pos + 1]) << 8
            let s2 = Int(decrypted[pos + 2]) << 16
            let s3 = Int(decrypted[pos + 3]) << 24
            let fsize = s0 | s1 | s2 | s3
            pos += 12 // 4-byte size + 8-byte filetime
            entries.append((rawName, fsize))
        }

        var dataCursor = pos
        for (name, size) in entries {
            guard size >= 0, dataCursor + size <= count else { break }
            let slice = Data(decrypted[dataCursor..<(dataCursor + size)])
            rawFiles[name] = slice
            if name.hasPrefix("reanim/") && (name.hasSuffix(".png") || name.hasSuffix(".jpg")) && !name.hasSuffix("_.png") && !name.hasSuffix("_.jpg") {
                let stem = URL(fileURLWithPath: name).deletingPathExtension().lastPathComponent
                let macroKey = "image_reanim_" + stem.replacingOccurrences(of: "-", with: "_").replacingOccurrences(of: ".", with: "_")
                reanimImageLookup[macroKey.lowercased()] = name
                reanimImageLookup[("image_reanim_" + stem).lowercased()] = name
            }
            dataCursor += size
        }

        // Special PopCap macro aliases in Resources.cpp
        reanimImageLookup["image_reanim_coin_gold_dollar"] = "reanim/coin_gold_dollar.png"
        reanimImageLookup["image_reanim_coin_silver_dollar"] = "reanim/coin_silver_dollar.png"
        reanimImageLookup["image_reanim_cornpult_kernal"] = "reanim/cornpult_kernal.png"
        reanimImageLookup["image_reanim_cornpult_butter"] = "reanim/cornpult_butter.png"
        reanimImageLookup["image_reanim_melonpult_melon"] = "reanim/melonpult_melon.png"
        reanimImageLookup["image_reanim_wintermelon_projectile"] = "reanim/wintermelon_projectile.png"
        reanimImageLookup["image_reanim_cabbagepult_cabbage"] = "reanim/cabbagepult_cabbage.png"
        reanimImageLookup["image_reanim_cobcannon_cob"] = "reanim/cobcannon_cob.png"

        return !rawFiles.isEmpty
    }

    public var isLoaded: Bool {
        lock.lock()
        defer { lock.unlock() }
        return !rawFiles.isEmpty
    }

    public var assetCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return rawFiles.count
    }

    public func image(at pakPath: String) -> CGImage? {
        let key = pakPath.replacingOccurrences(of: "\\", with: "/").lowercased()
        lock.lock()
        if let cached = imageCache[key] {
            lock.unlock()
            return cached
        }
        let data = rawFiles[key]
        lock.unlock()

        guard let data,
              let src = CGImageSourceCreateWithData(data as CFData, nil),
              let cg = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
            return nil
        }

        // Check if there is a PopCap companion alpha mask (`foo_.png` or `foo_.jpg`) for JPEG assets with masks
        var finalImage = cg
        if key.hasSuffix(".jpg") {
            let baseNoExt = String(key.dropLast(4))
            lock.lock()
            let maskData = rawFiles[baseNoExt + "_.png"] ?? rawFiles[baseNoExt + "_.jpg"]
            lock.unlock()
            if let maskData,
               let mSrc = CGImageSourceCreateWithData(maskData as CFData, nil),
               let maskCG = CGImageSourceCreateImageAtIndex(mSrc, 0, nil),
               let composed = Self.applyLuminanceAlphaMask(rgbImage: cg, maskImage: maskCG) {
                finalImage = composed
            }
        }

        lock.lock()
        imageCache[key] = finalImage
        lock.unlock()
        return finalImage
    }

    public func atlasCellImage(at pakPath: String, col: Int, row: Int, cols: Int, rows: Int) -> CGImage? {
        guard cols > 0, rows > 0 else { return nil }
        let c = ((col % cols) + cols) % cols
        let r = ((row % rows) + rows) % rows
        let cacheKey = "\(pakPath.lowercased())#\(c)_\(r)_\(cols)x\(rows)"
        lock.lock()
        if let hit = imageCache[cacheKey] {
            lock.unlock()
            return hit
        }
        lock.unlock()
        guard let sheet = image(at: pakPath) else { return nil }
        let cw = sheet.width / cols
        let ch = sheet.height / rows
        guard cw > 0, ch > 0,
              let cropped = sheet.cropping(to: CGRect(x: c * cw, y: r * ch, width: cw, height: ch)) else {
            return nil
        }
        lock.lock()
        imageCache[cacheKey] = cropped
        lock.unlock()
        return cropped
    }

    public func reanimPartImage(forMacro macro: String) -> CGImage? {
        let lower = macro.lowercased()
        lock.lock()
        var targetKey = reanimImageLookup[lower]
        if targetKey == nil {
            let stripped = lower.replacingOccurrences(of: "image_reanim_", with: "")
            let pngCandidate = "reanim/\(stripped).png"
            let jpgCandidate = "reanim/\(stripped).jpg"
            if rawFiles[pngCandidate] != nil {
                targetKey = pngCandidate
                reanimImageLookup[lower] = pngCandidate
            } else if rawFiles[jpgCandidate] != nil {
                targetKey = jpgCandidate
                reanimImageLookup[lower] = jpgCandidate
            } else if let fuzzy = rawFiles.keys.first(where: {
                $0.hasPrefix("reanim/") &&
                ($0.hasSuffix(".png") || $0.hasSuffix(".jpg")) &&
                !$0.hasSuffix("_.png") && !$0.hasSuffix("_.jpg") &&
                URL(fileURLWithPath: $0).deletingPathExtension().lastPathComponent
                    .replacingOccurrences(of: "_", with: "") == stripped.replacingOccurrences(of: "_", with: "")
            }) {
                targetKey = fuzzy
                reanimImageLookup[lower] = fuzzy
            }
        }
        lock.unlock()
        guard let targetKey else { return nil }
        return image(at: targetKey)
    }

    public func reanim(named fileName: String) -> ReanimDefinition? {
        let norm = fileName.hasPrefix("reanim/")
            ? fileName.lowercased()
            : "reanim/\(fileName.lowercased())"
        let fullKey = norm.hasSuffix(".reanim") ? norm : norm + ".reanim"

        lock.lock()
        if let cached = reanimCache[fullKey] {
            lock.unlock()
            return cached
        }
        let data = rawFiles[fullKey]
        lock.unlock()

        guard let data else { return nil }
        let parsed = Self.parseReanimXML(data)
        lock.lock()
        reanimCache[fullKey] = parsed
        lock.unlock()
        return parsed
    }

    private static func applyLuminanceAlphaMask(rgbImage: CGImage, maskImage: CGImage) -> CGImage? {
        let w = rgbImage.width
        let h = rgbImage.height
        guard w > 0, h > 0, maskImage.width == w, maskImage.height == h else { return nil }
        let cs = CGColorSpaceCreateDeviceRGB()
        var rgbBuf = [UInt8](repeating: 0, count: w * h * 4)
        var maskBuf = [UInt8](repeating: 0, count: w * h * 4)

        guard let ctx1 = CGContext(
            data: &rgbBuf, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
            space: cs, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ), let ctx2 = CGContext(
            data: &maskBuf, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
            space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        ctx1.draw(rgbImage, in: CGRect(x: 0, y: 0, width: w, height: h))
        ctx2.draw(maskImage, in: CGRect(x: 0, y: 0, width: w, height: h))

        var outBuf = [UInt8](repeating: 0, count: w * h * 4)
        for i in 0..<(w * h) {
            let a = Int(maskBuf[i * 4]) // grayscale mask channel
            outBuf[i * 4 + 0] = UInt8((Int(rgbBuf[i * 4 + 0]) * a) / 255)
            outBuf[i * 4 + 1] = UInt8((Int(rgbBuf[i * 4 + 1]) * a) / 255)
            outBuf[i * 4 + 2] = UInt8((Int(rgbBuf[i * 4 + 2]) * a) / 255)
            outBuf[i * 4 + 3] = UInt8(a)
        }

        guard let outCtx = CGContext(
            data: &outBuf, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
            space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        return outCtx.makeImage()
    }

    // Fast, deterministic PopCap .reanim XML parser with exact ReanimationFillInMissingData inheritance
    private static func parseReanimXML(_ data: Data) -> ReanimDefinition {
        let text = String(decoding: data, as: UTF8.self)
        var fps: Double = 12.0
        if let fpsRange = text.range(of: "<fps>"),
           let fpsEnd = text.range(of: "</fps>", range: fpsRange.upperBound..<text.endIndex),
           let val = Double(text[fpsRange.upperBound..<fpsEnd.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)) {
            fps = val
        }

        var tracks: [ReanimTrack] = []
        var searchCursor = text.startIndex
        while let trackStart = text.range(of: "<track>", range: searchCursor..<text.endIndex),
              let trackEnd = text.range(of: "</track>", range: trackStart.upperBound..<text.endIndex) {
            let chunk = text[trackStart.upperBound..<trackEnd.lowerBound]
            searchCursor = trackEnd.upperBound

            var trackName = ""
            if let nStart = chunk.range(of: "<name>"),
               let nEnd = chunk.range(of: "</name>", range: nStart.upperBound..<chunk.endIndex) {
                trackName = String(chunk[nStart.upperBound..<nEnd.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
            }

            var prevX: CGFloat = 0
            var prevY: CGFloat = 0
            var prevSX: CGFloat = 1
            var prevSY: CGFloat = 1
            var prevKX: CGFloat = 0
            var prevKY: CGFloat = 0
            var prevFrame: Int = 0
            var prevAlpha: CGFloat = 1
            var prevImage: String? = nil

            var keyframes: [ReanimKeyframe] = []
            var tCursor = chunk.startIndex
            while let tOpen = chunk.range(of: "<t>", range: tCursor..<chunk.endIndex),
                  let tClose = chunk.range(of: "</t>", range: tOpen.upperBound..<chunk.endIndex) {
                let body = chunk[tOpen.upperBound..<tClose.lowerBound]
                tCursor = tClose.upperBound

                if let v = extractFloat(in: body, tag: "x") { prevX = v }
                if let v = extractFloat(in: body, tag: "y") { prevY = v }
                if let v = extractFloat(in: body, tag: "sx") { prevSX = v }
                if let v = extractFloat(in: body, tag: "sy") { prevSY = v }
                if let v = extractFloat(in: body, tag: "kx") { prevKX = v }
                if let v = extractFloat(in: body, tag: "ky") { prevKY = v }
                if let v = extractFloat(in: body, tag: "f") { prevFrame = Int(v.rounded()) }
                if let v = extractFloat(in: body, tag: "a") { prevAlpha = v }
                if let img = extractString(in: body, tag: "i") { prevImage = img }

                keyframes.append(ReanimKeyframe(
                    x: prevX, y: prevY, sx: prevSX, sy: prevSY,
                    kx: prevKX, ky: prevKY, frame: prevFrame,
                    alpha: prevAlpha, imageKey: prevImage
                ))
            }

            tracks.append(ReanimTrack(name: trackName, frames: keyframes))
        }

        // Normalize frame array lengths to match track 0
        let maxLen = tracks.map(\.frames.count).max() ?? 0
        if maxLen > 0 {
            for idx in tracks.indices where tracks[idx].frames.count < maxLen {
                if let last = tracks[idx].frames.last {
                    tracks[idx].frames.append(contentsOf: Array(repeating: last, count: maxLen - tracks[idx].frames.count))
                }
            }
        }

        return ReanimDefinition(fps: fps, tracks: tracks)
    }

    private static func extractFloat(in slice: Substring, tag: String) -> CGFloat? {
        guard let s = extractString(in: slice, tag: tag), let d = Double(s) else { return nil }
        return CGFloat(d)
    }

    private static func extractString(in slice: Substring, tag: String) -> String? {
        let open = "<\(tag)>"
        let close = "</\(tag)>"
        guard let r1 = slice.range(of: open),
              let r2 = slice.range(of: close, range: r1.upperBound..<slice.endIndex) else {
            return nil
        }
        return String(slice[r1.upperBound..<r2.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // Draw a PopCap .reanim layer onto a TOP-DOWN CGContext (origin top-left, +Y downward)
    public func drawReanim(
        in ctx: CGContext,
        reanimName: String,
        layerName: String?,
        animProgress: Double,
        posX: CGFloat,
        posY: CGFloat,
        scaleX: CGFloat = 1.0,
        scaleY: CGFloat = 1.0,
        hiddenPrefixes: [String] = ["anim_waterline"],
        onlyPrefixes: [String]? = nil,
        tintColor: CGColor? = nil,
        tintStrength: CGFloat = 0.0
    ) {
        guard let def = reanim(named: reanimName), !def.tracks.isEmpty else { return }

        let span: (start: Int, count: Int)
        if let layerName, let found = def.layerSpan(named: layerName) {
            span = found
        } else if let idle = def.layerSpan(named: "anim_idle") {
            span = idle
        } else {
            span = (0, max(1, def.tracks[0].frames.count))
        }

        let clampedT = min(max(animProgress, 0.0), 0.9999)
        let exactPos = Double(span.start) + clampedT * Double(max(0, span.count - 1))
        let idx0 = min(max(0, Int(floor(exactPos))), def.tracks[0].frames.count - 1)
        let idx1 = min(idx0 + 1, min(span.start + span.count - 1, def.tracks[0].frames.count - 1))
        let frac = CGFloat(exactPos - floor(exactPos))

        ctx.saveGState()
        ctx.translateBy(x: posX, y: posY)
        ctx.scaleBy(x: scaleX, y: scaleY)

        for track in def.tracks {
            let tNameLower = track.name.lowercased()
            if hiddenPrefixes.contains(where: { tNameLower.hasPrefix($0.lowercased()) }) {
                continue
            }
            if let onlyPrefixes, !onlyPrefixes.contains(where: { tNameLower.hasPrefix($0.lowercased()) }) {
                continue
            }
            guard idx0 < track.frames.count else { continue }
            let f0 = track.frames[idx0]
            let f1 = track.frames[idx1]
            guard f0.frame >= 0, let macro = f0.imageKey, let partImg = reanimPartImage(forMacro: macro) else {
                continue
            }

            let tx = f0.x + (f1.x - f0.x) * frac
            let ty = f0.y + (f1.y - f0.y) * frac
            let sx = f0.sx + (f1.sx - f0.sx) * frac
            let sy = f0.sy + (f1.sy - f0.sy) * frac

            var kx1 = f1.kx
            if abs(kx1 - f0.kx) > 180 { kx1 = f0.kx }
            var ky1 = f1.ky
            if abs(ky1 - f0.ky) > 180 { ky1 = f0.ky }
            let kx = f0.kx + (kx1 - f0.kx) * frac
            let ky = f0.ky + (ky1 - f0.ky) * frac
            let alpha = min(max(f0.alpha + (f1.alpha - f0.alpha) * frac, 0), 1)
            guard alpha > 0.01 else { continue }

            // Exact PopCap MatrixFromTransform in top-down space:
            // screenX = tx + cos(-kx)*sx * u + sin(-ky)*sy * v
            // screenY = ty - sin(-kx)*sx * u + cos(-ky)*sy * v
            let radX = -kx * .pi / 180.0
            let radY = -ky * .pi / 180.0
            let matrix = CGAffineTransform(
                a: cos(radX) * sx,
                b: -sin(radX) * sx,
                c: sin(radY) * sy,
                d: cos(radY) * sy,
                tx: tx,
                ty: ty
            )

            ctx.saveGState()
            ctx.concatenate(matrix)
            ctx.setAlpha(alpha)
            // Because context is top-down (flipped Y), flip image upright within [0..w, 0..h]
            let w = CGFloat(partImg.width)
            let h = CGFloat(partImg.height)
            ctx.translateBy(x: 0, y: h)
            ctx.scaleBy(x: 1, y: -1)
            let rect = CGRect(x: 0, y: 0, width: w, height: h)
            ctx.draw(partImg, in: rect)

            if let tintColor, tintStrength > 0.01 {
                ctx.clip(to: rect, mask: partImg)
                ctx.setBlendMode(.sourceAtop)
                ctx.setFillColor(tintColor.copy(alpha: tintStrength) ?? tintColor)
                ctx.fill(rect)
            }
            ctx.restoreGState()
        }

        ctx.restoreGState()
    }
}
