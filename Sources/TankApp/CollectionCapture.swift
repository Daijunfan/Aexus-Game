import AppKit
import ImageIO
import SwiftUI
import TankCore
import UniformTypeIdentifiers

@MainActor
enum CollectionCapture {
    static func render(to directory: URL) throws {
        let root = try TankResources.directory()
        let catalog = try TankCatalog.load(from: root)
        guard let firstGame = catalog.games.first else {
            throw TankCoreError.invalidCatalogFormat("catalog contains no games")
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let bounds = NSRect(x: 0, y: 0, width: 1200, height: 780)
        for (appearance, filename, god) in [
            (NSAppearance.Name.aqua, "lobby-light.png", false),
            (NSAppearance.Name.darkAqua, "lobby-dark.png", true)
        ] {
            let lobby = TankLobbyView(
                frame: bounds,
                catalog: catalog,
                resourcesRoot: root,
                selectedGameID: firstGame.id,
                godMode: god,
                history: [firstGame.id: 3]
            )
            try capture(lobby, appearance: appearance, to: directory.appendingPathComponent(filename))
        }

        let state = AssistState()
        state.enabled = ["base", "fire", "life1"]
        state.currentStage = 12
        for (page, game, filename) in [
            (AssistPage.cheats, firstGame, "cheats.png"),
            (.keys, catalog.game(id: "tank-trouble") ?? firstGame, "controls.png")
        ] {
            let renderer = ImageRenderer(content: TankAssistView(game: game, page: page, state: state, capture: true)
                .frame(width: 422).fixedSize(horizontal: false, vertical: true))
            renderer.scale = 2
            guard let cg = renderer.cgImage,
                  let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) else {
                throw CocoaError(.fileWriteUnknown)
            }
            try png.write(to: directory.appendingPathComponent(filename), options: .atomic)
        }

        let showcaseGame = catalog.games.first(where: {
            FileManager.default.fileExists(atPath: $0.imageURL("gameplay", in: root).path)
        }) ?? firstGame

        let stageView = NSImageView(frame: bounds)
        stageView.image = NSImage(contentsOf: showcaseGame.imageURL("gameplay", in: root))
            ?? NSImage(contentsOf: showcaseGame.imageURL("cover", in: root))
        stageView.imageScaling = .scaleProportionallyUpOrDown

        let stage = PlayerStage(frame: bounds, game: showcaseGame, god: true, muted: true, surface: stageView)
        try capture(stage, appearance: .darkAqua, to: directory.appendingPathComponent("toolbar.png"))
    }

    private static func capture(_ view: NSView, appearance: NSAppearance.Name, to url: URL) throws {
        let bounds = view.bounds
        let window = NSWindow(contentRect: bounds, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: appearance)
        window.contentView = view
        defer {
            window.contentView = nil
            window.close()
        }
        view.needsLayout = true
        view.layoutSubtreeIfNeeded()

        var vector = Data()
        view.effectiveAppearance.performAsCurrentDrawingAppearance {
            vector = view.dataWithPDF(inside: bounds)
        }

        let size = NSSize(width: bounds.width * 2, height: bounds.height * 2)
        guard let provider = CGDataProvider(data: vector as CFData),
              let pdf = CGPDFDocument(provider),
              let page = pdf.page(at: 1),
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                data: nil,
                width: Int(size.width),
                height: Int(size.height),
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else {
            throw CocoaError(.fileWriteUnknown)
        }

        context.setFillColor(appearance == .darkAqua ? CGColor(gray: 0.08, alpha: 1) : CGColor(gray: 0.96, alpha: 1))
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
        guard CGImageDestinationFinalize(destination) else {
            throw CocoaError(.fileWriteUnknown)
        }
    }
}
