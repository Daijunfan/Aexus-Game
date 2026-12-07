import AppKit
import HoboRenderer
import ImageIO
import UniformTypeIdentifiers

@MainActor
enum CollectionCapture {
    static func render(to directory: URL) throws {
        let root = try OriginalResources.directory()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for edition in HoboEdition.all where edition.image("cover", at: root) == nil {
            throw NSError(domain: "CollectionCapture", code: 1, userInfo: [NSLocalizedDescriptionKey: "Missing cover for \(edition.id)"])
        }
        let bounds = NSRect(x: 0, y: 0, width: 1110, height: 716)
        for (name, file, god) in [(NSAppearance.Name.aqua, "lobby-light.png", false),
                                  (.darkAqua, "lobby-dark.png", true)] {
            let lobby = CollectionLobby(frame: bounds, root: root, selected: 0, godMode: god, history: [:])
            try capture(lobby, appearance: name, to: directory.appendingPathComponent(file))
        }
        let edition = HoboEdition.all[6]
        guard let still = edition.image("gameplay", at: root) else {
            throw NSError(domain: "CollectionCapture", code: 2, userInfo: [NSLocalizedDescriptionKey: "Missing gameplay capture for \(edition.id)"])
        }
        let frame = NSImageView(frame: bounds)
        frame.image = still
        frame.imageScaling = .scaleProportionallyUpOrDown
        let stage = PlayerStage(frame: bounds, edition: edition, god: true, muted: true, surface: frame)
        try capture(stage, appearance: .darkAqua, to: directory.appendingPathComponent("toolbar.png"))
    }

    private static func capture(_ view: NSView, appearance: NSAppearance.Name, to url: URL) throws {
        let bounds = view.bounds
        let window = NSWindow(contentRect: bounds, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: appearance)
        window.contentView = view
        defer { window.contentView = nil; window.close() }
        view.needsLayout = true
        view.layoutSubtreeIfNeeded()
        var vector = Data()
        view.effectiveAppearance.performAsCurrentDrawingAppearance { vector = view.dataWithPDF(inside: bounds) }
        let size = NSSize(width: bounds.width * 2, height: bounds.height * 2)
        guard let provider = CGDataProvider(data: vector as CFData), let pdf = CGPDFDocument(provider),
              let page = pdf.page(at: 1),
              let context = CGContext(data: nil, width: Int(size.width), height: Int(size.height),
                                      bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw CocoaError(.fileWriteUnknown)
        }
        context.setFillColor(appearance == .darkAqua ? CGColor(gray: 0.13, alpha: 1) : CGColor(gray: 0.96, alpha: 1))
        context.fill(CGRect(origin: .zero, size: size))
        let pageBox = page.getBoxRect(.mediaBox)
        context.scaleBy(x: size.width / pageBox.width, y: size.height / pageBox.height)
        context.translateBy(x: -pageBox.minX, y: -pageBox.minY)
        context.drawPDFPage(page)
        guard let image = context.makeImage(),
              let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            throw CocoaError(.fileWriteUnknown)
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown) }
    }
}
