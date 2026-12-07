import AppKit
import Foundation
import WebKit
import MarioCore
import MarioLevels
import MarioSprites
import MarioAudio
import MarioCombatCatalog

@MainActor
enum HeadlessAuditAndSnapshots {

    private struct ExpectedSWFRoute: Encodable {
        let edition: String
        let mode: String
        let source: String
        let width: Int
        let height: Int
        let fps: Double
    }

    /// Runs silent headless verification of all 6 Mario Combat SWFs (both Original & Invincible = 12 routes)
    /// or a fast representative subset when `allRoutes == false`.
    static func verifyCombatSWFHeadless(allRoutes: Bool) throws {
        NSApplication.shared.setActivationPolicy(.prohibited)
        let resources = try CombatResources.directory()
        let lines = try GameCatalog.validate(root: resources)
        guard lines.count == 12 else {
            throw NSError(domain: "HeadlessAudit", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "Expected 12 verified SWF hashes, got \(lines.count)"
            ])
        }
        let editions = try GameCatalog.load(from: resources)
        guard editions.count == 6 else {
            throw NSError(domain: "HeadlessAudit", code: 2, userInfo: [
                NSLocalizedDescriptionKey: "Expected 6 Mario Combat editions, got \(editions.count)"
            ])
        }

        if allRoutes {
            for edition in editions {
                for invincible in [false, true] {
                    try verifySingleSWFRoute(
                        edition: edition,
                        invincible: invincible,
                        resources: resources,
                        snapshotURL: nil
                    )
                }
            }
        } else if let first = editions.first {
            try verifySingleSWFRoute(
                edition: first,
                invincible: true,
                resources: resources,
                snapshotURL: nil
            )
        }

        guard try MarioAudioBridge.verifyOffline() else {
            throw NSError(domain: "HeadlessAudit", code: 3, userInfo: [
                NSLocalizedDescriptionKey: "Offline stereo PCM bridge check failed"
            ])
        }
    }

    static func renderFullUIAuditSuite(to outDir: URL) throws {
        NSApplication.shared.setActivationPolicy(.prohibited)
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

        let resources = try CombatResources.directory()
        let editions = try GameCatalog.load(from: resources)
        let invMap = Dictionary(uniqueKeysWithValues: editions.enumerated().map { ($1.id, $0 % 2 == 0) })

        // 1. Unified Flagship Lobby (@2x: 2560x1760)
        let lobbyBounds = NSRect(x: 0, y: 0, width: 1280, height: 880)
        let lobbyView = MarioCollectionLobbyView(
            frame: lobbyBounds,
            resources: resources,
            editions: editions,
            selectedID: MarioCollectionLobbyView.classicHeroID,
            invincibleByID: invMap
        )
        try captureNativeView(lobbyView, to: outDir.appendingPathComponent("lobby_2x.png"), scale: 2)

        // 2. Classic 1985 Pure Stage (@2x: 2560x1760, all cheats OFF -> 100% pure 1985 HUD)
        let levels = MarioLevelRegistry.levelMap()
        let simPure = GameSimulation(levels: levels, startingLevel: .w1_1, topScore: 124_800)
        simPure.warpToLevel(.w1_1, preserveForm: false)
        for f in 0..<180 {
            let inp: InputButtons = (f >= 60 && f <= 82) ? [.right, .run, .jump] : [.right, .run]
            _ = simPure.step(input: inp)
        }
        let renderer = NESFrameRenderer()
        let pureFB = renderer.upscale(renderer.render(snapshot: simPure.currentSnapshot), scale: 3, crtScanlines: false)
        let pureImgView = NSImageView(frame: NSRect(x: 0, y: 0, width: 768, height: 720))
        pureImgView.image = frameBufferToNSImage(pureFB)
        pureImgView.imageScaling = .scaleProportionallyUpOrDown

        let pureStage = ClassicStagePreviewSnapshotView(
            frame: NSRect(x: 0, y: 0, width: 1280, height: 880),
            levelCode: "1-1",
            cheatCount: 0,
            trainerOpen: false,
            screenImage: frameBufferToNSImage(pureFB)
        )
        try captureNativeView(pureStage, to: outDir.appendingPathComponent("classic_1985_pure_2x.png"), scale: 2)

        // 3. Classic 1985 Starman Multi-Palette Flash + Instant Enemy Knock-Off (@4x: 1024x960)
        let simStar = GameSimulation(levels: levels, startingLevel: .w1_1, topScore: 168_400)
        simStar.jumpToStage(.w1_1, preserveTrainer: false, skipIntro: true)
        _ = simStar.toggleInfiniteLives()
        _ = simStar.toggleKeepBestPowerUp()
        _ = simStar.toggleStarmanInvincible()
        _ = simStar.toggleContinuousJump()
        _ = simStar.toggleHighJump()
        _ = simStar.toggleSuperSpeed()
        _ = simStar.fillCoinsToMax()

        var starState = simStar.exportSavedState()
        starState.mario.x = 20.0 * 16.0
        starState.mario.y = 11.0 * 16.0
        starState.mario.onGround = true
        starState.cameraX = 13.0 * 16.0
        starState.enemies = [
            EnemyEntity(id: 7001, kind: .goomba, phase: .walking, x: 20.0 * 16.0 + 4.0, y: 12.0 * 16.0, vx: -0.5, vy: 0, activated: true, alive: true),
            EnemyEntity(id: 7002, kind: .koopaGreen, phase: .walking, x: 21.2 * 16.0, y: 11.5 * 16.0, vx: -0.5, vy: 0, activated: true, alive: true)
        ]
        simStar.restoreState(starState)
        for _ in 0..<5 {
            _ = simStar.step(input: [.right, .run])
        }
        _ = simStar.spawnStarmanItem()
        let starFB = renderer.upscale(renderer.render(snapshot: simStar.currentSnapshot), scale: 4, crtScanlines: false)
        try NESFrameRenderer.writePNG(starFB, to: outDir.appendingPathComponent("classic_starman_hit_2x.png").path)

        // 4. Independent Non-Freezing Classic Trainer & 32-Stage Panel (@2x: 888x1608)
        let trainerView = ClassicTrainerContentView(
            frame: NSRect(x: 0, y: 0, width: 444, height: 804),
            stageCatalog: MarioLevelRegistry.stageCatalogEntries
        )
        trainerView.sync(
            config: simStar.trainerConfig,
            levelID: .w4_2,
            coins: 99,
            lives: 99
        )
        try captureNativeView(trainerView, to: outDir.appendingPathComponent("classic_trainer_panel_2x.png"), scale: 2)

        // 5. Independent Non-Freezing Mario Combat Moves & Combos Panel (@2x: 832x1360)
        let deluxe = editions.first(where: { $0.id == "mario-combat-deluxe" }) ?? editions[0]
        let movesView = CombatMovesContentView(
            frame: NSRect(x: 0, y: 0, width: 416, height: 680),
            edition: deluxe,
            invincible: true
        )
        try captureNativeView(movesView, to: outDir.appendingPathComponent("combat_moves_panel_2x.png"), scale: 2)

        // 6. Live Offscreen Ruffle Mario Combat Stage (@2x: 2560x1760)
        try verifySingleSWFRoute(
            edition: deluxe,
            invincible: true,
            resources: resources,
            snapshotURL: outDir.appendingPathComponent("combat_gameplay_2x.png")
        )
    }

    static func renderSingleLobbySnapshot(to output: URL, scale: Int) throws {
        NSApplication.shared.setActivationPolicy(.prohibited)
        let resources = try CombatResources.directory()
        let editions = try GameCatalog.load(from: resources)
        let lobbyView = MarioCollectionLobbyView(
            frame: NSRect(x: 0, y: 0, width: 1280, height: 880),
            resources: resources,
            editions: editions,
            selectedID: MarioCollectionLobbyView.classicHeroID,
            invincibleByID: [:]
        )
        try captureNativeView(lobbyView, to: output, scale: max(1, min(4, scale)))
    }

    static func renderSingleCombatSnapshot(editionID: String, invincible: Bool, to output: URL) throws {
        NSApplication.shared.setActivationPolicy(.prohibited)
        let resources = try CombatResources.directory()
        let edition = try GameCatalog.edition(id: editionID, from: resources)
        try verifySingleSWFRoute(
            edition: edition,
            invincible: invincible,
            resources: resources,
            snapshotURL: output
        )
    }

    private static func verifySingleSWFRoute(
        edition: GameEdition,
        invincible: Bool,
        resources: URL,
        snapshotURL: URL?
    ) throws {
        let mode = invincible ? "invincible" : "original"
        let routeLabel = "\(edition.id)/\(mode)"
        let expectation = ExpectedSWFRoute(
            edition: edition.id,
            mode: mode,
            source: edition.movie(invincible: invincible),
            width: edition.width,
            height: edition.height,
            fps: edition.fps
        )
        let expectedJSON = String(data: try JSONEncoder().encode(expectation), encoding: .utf8) ?? "{}"
        let probeScript = "(() => {\nconst expected = \(expectedJSON);\n\(probeBody)\n})()"

        let bounds = snapshotURL == nil
            ? NSRect(x: 0, y: 0, width: CGFloat(edition.width), height: CGFloat(edition.height))
            : NSRect(x: 0, y: 0, width: 1280, height: 880 - CombatStageContainerView.barHeight)
        let window = NSWindow(contentRect: bounds, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)

        let view = OriginalGameView(
            frame: bounds,
            resources: resources,
            offscreen: true,
            edition: edition.id,
            invincible: invincible,
            startMuted: true
        )
        view.setAllMediaPlaybackSuspended(true, completionHandler: nil)
        window.contentView = view
        view.layoutSubtreeIfNeeded()

        var outcome: Result<Void, Error>?
        var lastState = "waiting for WebKit"

        let probe = Task { @MainActor in
            do {
                while true {
                    try Task.checkCancellation()
                    if view.isLoading {
                        try await Task.sleep(for: .milliseconds(120))
                        continue
                    }
                    let val = try await view.evaluateJavaScript(probeScript, in: nil, contentWorld: .page)
                    try Task.checkCancellation()
                    guard let state = val as? String else {
                        throw NSError(domain: "HeadlessAudit", code: 10, userInfo: [NSLocalizedDescriptionKey: "Invalid host state"])
                    }
                    lastState = state
                    if state.hasPrefix("error:") {
                        throw NSError(domain: "HeadlessAudit", code: 11, userInfo: [NSLocalizedDescriptionKey: state])
                    }
                    if state == "ready" { break }
                    try await Task.sleep(for: .milliseconds(120))
                }
                if let snapshotURL {
                    try await exportCombatStagePNG(view: view, edition: edition, invincible: invincible, to: snapshotURL)
                }
                outcome = .success(())
            } catch {
                outcome = .failure(error)
            }
        }
        defer {
            probe.cancel()
            view.shutdown()
            window.contentView = nil
            window.close()
        }

        let deadline = ProcessInfo.processInfo.systemUptime + 45
        while outcome == nil && ProcessInfo.processInfo.systemUptime < deadline {
            _ = RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.04))
        }
        guard let outcome else {
            throw NSError(domain: "HeadlessAudit", code: 12, userInfo: [
                NSLocalizedDescriptionKey: "\(routeLabel): timed out (\(lastState))"
            ])
        }
        try outcome.get()
    }

    private static func exportCombatStagePNG(
        view: WKWebView,
        edition: GameEdition,
        invincible: Bool,
        to output: URL
    ) async throws {
        let value = try await view.evaluateJavaScript("""
            (() => {
                const canvas = window.marioHost?.player?.shadowRoot?.querySelector("canvas");
                if (!canvas || !canvas.width || !canvas.height) throw new Error("Canvas unavailable");
                return canvas.toDataURL("image/png");
            })()
            """, in: nil, contentWorld: .page)
        let prefix = "data:image/png;base64,"
        guard let encoded = value as? String,
              encoded.hasPrefix(prefix),
              let pngData = Data(base64Encoded: String(encoded.dropFirst(prefix.count))),
              let image = NSImage(data: pngData) else {
            throw NSError(domain: "HeadlessAudit", code: 13, userInfo: [NSLocalizedDescriptionKey: "Failed to read Ruffle canvas PNG"])
        }

        let bounds = NSRect(x: 0, y: 0, width: 1280, height: 880)
        let surface = NSImageView(frame: NSRect(x: 0, y: 0, width: bounds.width, height: bounds.height - CombatStageContainerView.barHeight))
        surface.image = image
        surface.imageScaling = .scaleProportionallyUpOrDown
        let stage = CombatStageContainerView(
            frame: bounds,
            edition: edition,
            invincible: invincible,
            muted: true,
            movesOpen: true,
            surface: surface
        )
        try captureNativeView(stage, to: output, scale: 2)
    }

    static func captureNativeView(_ view: NSView, to output: URL, scale: Int) throws {
        let bounds = view.bounds
        let window = NSWindow(contentRect: bounds, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = view
        defer {
            window.contentView = nil
            window.close()
        }
        view.needsLayout = true
        view.layoutSubtreeIfNeeded()

        var pdfData = Data()
        view.effectiveAppearance.performAsCurrentDrawingAppearance {
            pdfData = view.dataWithPDF(inside: bounds)
        }
        let pxW = Int(bounds.width * CGFloat(scale))
        let pxH = Int(bounds.height * CGFloat(scale))
        guard let provider = CGDataProvider(data: pdfData as CFData),
              let pdf = CGPDFDocument(provider),
              let page = pdf.page(at: 1),
              let cs = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                  data: nil,
                  width: pxW,
                  height: pxH,
                  bitsPerComponent: 8,
                  bytesPerRow: 0,
                  space: cs,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else {
            throw NSError(domain: "HeadlessAudit", code: 20, userInfo: [NSLocalizedDescriptionKey: "Failed to create CGContext"])
        }
        let box = page.getBoxRect(.mediaBox)
        ctx.setFillColor(CGColor(red: 0.07, green: 0.06, blue: 0.055, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: pxW, height: pxH))
        ctx.scaleBy(x: CGFloat(pxW) / max(1, box.width), y: CGFloat(pxH) / max(1, box.height))
        ctx.translateBy(x: -box.minX, y: -box.minY)
        ctx.drawPDFPage(page)

        guard let cgImg = ctx.makeImage() else {
            throw NSError(domain: "HeadlessAudit", code: 21, userInfo: [NSLocalizedDescriptionKey: "Failed to rasterize PDF"])
        }
        let rep = NSBitmapImageRep(cgImage: cgImg)
        rep.size = bounds.size
        guard let png = rep.representation(using: .png, properties: [:]) else {
            throw NSError(domain: "HeadlessAudit", code: 22, userInfo: [NSLocalizedDescriptionKey: "Failed to encode PNG"])
        }
        try FileManager.default.createDirectory(at: output.deletingLastPathComponent(), withIntermediateDirectories: true)
        try png.write(to: output, options: .atomic)
    }

    private static let probeBody = """
        const host = window.marioHost;
        if (!host) return "waiting for player host";
        if (host.error) return "error: " + String(host.error);
        if (host.ready !== true) return "loading movie";
        if (host.edition !== expected.edition || host.mode !== expected.mode ||
            !String(host.source).endsWith(expected.source)) {
            return "error: unexpected edition, mode, or source route";
        }
        if (!host.player || typeof host.player.ruffle !== "function") {
            return "error: missing Ruffle player API";
        }
        const api = host.player.ruffle();
        const metadata = api.metadata;
        if (!metadata) return "waiting for movie metadata";
        if (!(metadata.width > 0 && metadata.height > 0 && metadata.frameRate > 0)) {
            return "error: invalid movie metadata";
        }
        if (Math.abs(metadata.width - expected.width) > 1 ||
            Math.abs(metadata.height - expected.height) > 1 ||
            Math.abs(metadata.frameRate - expected.fps) > 0.1) {
            return "error: catalog metadata mismatch: " + metadata.width + "x" +
                metadata.height + " @ " + metadata.frameRate;
        }
        host.setMuted(true);
        api.volume = 0;
        if (api.volume !== 0) return "error: could not mute the movie";
        if (!host.offscreenClockStarted) {
            host.offscreenClockStarted = true;
            api.resume();
            if (document.hidden) document.dispatchEvent(new Event("visibilitychange"));
        }
        const canvas = host.player.shadowRoot?.querySelector("canvas");
        if (!canvas || !canvas.width || !canvas.height) return "waiting for movie canvas";
        const sample = document.createElement("canvas");
        sample.width = 64;
        sample.height = 48;
        const context = sample.getContext("2d", {willReadFrequently: true});
        if (!context) return "error: could not create canvas sampler";
        try {
            context.drawImage(canvas, 0, 0, sample.width, sample.height);
            const pixels = context.getImageData(0, 0, sample.width, sample.height).data;
            const colors = new Set();
            let litPixels = 0;
            for (let i = 0; i < pixels.length; i += 4) {
                if (pixels[i + 3] < 128) continue;
                const red = pixels[i], green = pixels[i + 1], blue = pixels[i + 2];
                if (Math.max(red, green, blue) > 24) litPixels += 1;
                colors.add(((red >> 4) << 8) | ((green >> 4) << 4) | (blue >> 4));
                if (litPixels >= 12 && colors.size >= 4) return "ready";
            }
            return "waiting for painted canvas";
        } catch (error) {
            return "error: canvas cannot be read: " + String(error);
        }
        """
}

@MainActor
private final class CrispPixelPreviewView: NSView {
    var image: NSImage?
    override var isFlipped: Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.setFill()
        bounds.fill()
        guard let image else { return }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current?.imageInterpolation = .none
        image.draw(in: bounds, from: .zero, operation: .sourceOver, fraction: 1.0, respectFlipped: true, hints: nil)
        NSGraphicsContext.restoreGraphicsState()
    }
}

@MainActor
private final class ClassicStagePreviewSnapshotView: NSView {
    private let container: ClassicStageContainerView
    private let overlayView = CrispPixelPreviewView(frame: .zero)

    override var isFlipped: Bool { true }

    init(frame: NSRect, levelCode: String, cheatCount: Int, trainerOpen: Bool, screenImage: NSImage?) {
        let dummyPixel = MetalPixelView(frame: .zero)
        self.container = ClassicStageContainerView(frame: frame, pixelView: dummyPixel)
        super.init(frame: frame)
        overlayView.image = screenImage
        container.updateStatus(levelCode: levelCode, trainerOpen: trainerOpen, cheatCount: cheatCount, muted: false)
        addSubview(container)
        addSubview(overlayView)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func layout() {
        super.layout()
        container.frame = bounds
        container.layoutSubtreeIfNeeded()
        overlayView.frame = container.pixelView.frame
    }
}
