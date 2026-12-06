import AppKit
import Foundation
import MarioCombatCore
import WebKit

/// Diagnostic commands create only unordered windows and never attach an audio device.
@MainActor
enum AppDiagnostics {
    static func run(options: AppLaunchOptions) throws {
        let resources = try GameResources.directory()
        let editions = try GameCatalog.load(from: resources)
        guard !editions.isEmpty else {
            throw AppFailure("The game catalog contains no editions.")
        }

        switch options.command {
        case .selfTest:
            try validateResources(at: resources)
            let edition = try selectedEdition(options.editionID, in: editions)
            try checkPlayer(edition: edition, invincible: options.invincible,
                            resources: resources, snapshotURL: nil)
            try checkNativeAudio()
            print("SELF_TEST_OK edition=\(edition.id) mode=\(modeName(options.invincible))")
        case .selfTestAll:
            try validateResources(at: resources)
            var routes = 0
            for edition in editions {
                for invincible in [false, true] {
                    try checkPlayer(edition: edition, invincible: invincible,
                                    resources: resources, snapshotURL: nil)
                    routes += 1
                }
            }
            try checkNativeAudio()
            print("SELF_TEST_ALL_OK routes=\(routes) nativeAudio=offline")
        case .playerSnapshot(let output):
            let edition = try selectedEdition(options.editionID, in: editions)
            try checkPlayer(edition: edition, invincible: options.invincible,
                            resources: resources, snapshotURL: output)
            print("PLAYER_SNAPSHOT_OK edition=\(edition.id) mode=\(modeName(options.invincible)) path=\(output.path)")
        case .renderLobby(let output, let scale):
            let selected = try selectedEdition(options.editionID, in: editions)
            try renderLobby(resources: resources, editions: editions,
                            selected: selected, invincible: options.invincible,
                            output: output, scale: scale)
            print("LOBBY_RENDER_OK width=\(1240 * scale) height=\(860 * scale) path=\(output.path)")
        case .play, .help:
            throw AppFailure("This command is not an offscreen diagnostic.")
        }
    }

    private static func modeName(_ invincible: Bool) -> String {
        invincible ? "invincible" : "original"
    }

    private static func selectedEdition(_ id: String?, in editions: [GameEdition]) throws -> GameEdition {
        if let id {
            guard let edition = editions.first(where: { $0.id == id }) else {
                throw AppFailure("Unknown edition: \(id). Available: \(editions.map(\.id).joined(separator: ", ")).")
            }
            return edition
        }
        guard let first = editions.first else {
            throw AppFailure("The game catalog contains no editions.")
        }
        return first
    }

    private static func validateResources(at resources: URL) throws {
        for line in try GameCatalog.validate(root: resources) {
            print("RESOURCE_OK \(line)")
        }
    }

    private static func checkNativeAudio() throws {
        guard try MarioAudioBridge.verifyOffline() else {
            throw AppFailure("Native offline stereo decoding or mixing failed.")
        }
        print("OFFLINE_AUDIO_OK")
    }

    private struct ExpectedRoute: Encodable {
        let edition: String
        let mode: String
        let source: String
        let width: Int
        let height: Int
        let fps: Double
    }

    private static func checkPlayer(edition: GameEdition, invincible: Bool,
                                    resources: URL, snapshotURL: URL?) throws {
        guard edition.width > 0, edition.height > 0, edition.fps > 0 else {
            throw AppFailure("\(edition.id): invalid catalog stage dimensions or frame rate.")
        }
        let mode = modeName(invincible)
        let routeLabel = "\(edition.id)/\(mode)"
        let expectation = ExpectedRoute(edition: edition.id, mode: mode,
                                        source: edition.movie(invincible: invincible),
                                        width: edition.width, height: edition.height, fps: edition.fps)
        guard let expectedJSON = String(data: try JSONEncoder().encode(expectation), encoding: .utf8) else {
            throw AppFailure("\(routeLabel): could not encode the expected route.")
        }
        let probeSource = "const expected = \(expectedJSON);\n" + probeBody
        let probeScript = "(() => {\n\(probeSource)\n})()"

        // Match the real native player's viewport when capturing its full root view.
        let bounds = snapshotURL == nil
            ? NSRect(x: 0, y: 0, width: CGFloat(edition.width), height: CGFloat(edition.height))
            : NSRect(x: 0, y: 0, width: 1240, height: 860 - PlayerStage.barHeight)
        let window = NSWindow(contentRect: bounds, styleMask: [.borderless],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        let view = OriginalGameView(frame: bounds, resources: resources, offscreen: true,
                                    edition: edition.id, invincible: invincible, startMuted: true)
        // This is set before a run-loop turn can deliver movie data. The native
        // bridge is also disabled by OriginalGameView's offscreen argument.
        view.setAllMediaPlaybackSuspended(true, completionHandler: nil)
        window.contentView = view
        view.layoutSubtreeIfNeeded()

        print("ROUTE_LOADING edition=\(edition.id) mode=\(mode)")
        var outcome: Result<Void, Error>?
        var lastState = "waiting for WebKit"
        let probe = Task { @MainActor in
            do {
                while true {
                    try Task.checkCancellation()
                    if view.isLoading {
                        try await Task.sleep(for: .milliseconds(150))
                        continue
                    }
                    let value = try await view.evaluateJavaScript(probeScript, in: nil, contentWorld: .page)
                    try Task.checkCancellation()
                    guard let state = value as? String else {
                        throw AppFailure("Unexpected response from the player host.")
                    }
                    lastState = state
                    if state.hasPrefix("error:") {
                        throw AppFailure(state)
                    }
                    if state == "ready" { break }
                    try await Task.sleep(for: .milliseconds(150))
                }
                if let snapshotURL {
                    lastState = "capturing the rendered movie and native player controls"
                    try await savePlayerSnapshot(of: view, edition: edition,
                                                 invincible: invincible, to: snapshotURL)
                }
                try Task.checkCancellation()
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

        // Service AppKit and WebKit without running or activating NSApplication.
        let deadline = ProcessInfo.processInfo.systemUptime + 60
        while outcome == nil && ProcessInfo.processInfo.systemUptime < deadline {
            _ = RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.05))
        }
        guard let outcome else {
            throw AppFailure("\(routeLabel): timed out (\(lastState)); URL=\(view.url?.absoluteString ?? "unavailable"), progress=\(view.estimatedProgress).")
        }
        do {
            try outcome.get()
        } catch {
            throw AppFailure("\(routeLabel): \(error.localizedDescription)")
        }
        print("ROUTE_OK edition=\(edition.id) mode=\(mode) metadata=matched canvas=painted muted=true")
    }

    private static func savePlayerSnapshot(of view: WKWebView, edition: GameEdition,
                                           invincible: Bool, to output: URL) async throws {
        let value = try await view.evaluateJavaScript("""
            (() => {
                const canvas = window.marioHost?.player?.shadowRoot?.querySelector("canvas");
                if (!canvas || !canvas.width || !canvas.height) throw new Error("Movie canvas is unavailable.");
                return canvas.toDataURL("image/png");
            })()
            """, in: nil, contentWorld: .page)
        try Task.checkCancellation()
        let prefix = "data:image/png;base64,"
        guard let encoded = value as? String, encoded.hasPrefix(prefix),
              let png = Data(base64Encoded: String(encoded.dropFirst(prefix.count))),
              let bitmap = NSBitmapImageRep(data: png),
              bitmap.pixelsWide > 0, bitmap.pixelsHigh > 0,
              let image = NSImage(data: png) else {
            throw AppFailure("The rendered movie canvas did not produce a valid PNG.")
        }
        let bounds = NSRect(x: 0, y: 0, width: 1240, height: 860)
        let surface = NSImageView(frame: NSRect(x: 0, y: 0, width: bounds.width,
                                                height: bounds.height - PlayerStage.barHeight))
        surface.image = image
        surface.imageScaling = .scaleProportionallyUpOrDown
        let stage = PlayerStage(frame: bounds, edition: edition, invincible: invincible,
                                muted: true, surface: surface)
        // Use the same native PlayerStage as normal play; the image is the actual
        // frame just read from Ruffle, with no replacement or invented game content.
        try captureNativeView(stage, to: output, scale: 2)
    }

    private static func renderLobby(resources: URL, editions: [GameEdition],
                                    selected: GameEdition, invincible: Bool,
                                    output: URL, scale: Int) throws {
        guard (1...4).contains(scale) else {
            throw AppFailure("--scale must be an integer from 1 through 4.")
        }
        for edition in editions {
            guard let image = NSImage(contentsOf: resources.appendingPathComponent(edition.cover)),
                  image.size.width > 0, image.size.height > 0 else {
                throw AppFailure("Missing or invalid real cover for \(edition.id): \(edition.cover).")
            }
        }
        let bounds = NSRect(x: 0, y: 0, width: 1240, height: 860)
        let modes = Dictionary(uniqueKeysWithValues: editions.map { ($0.id, invincible) })
        let lobby = CollectionLobby(frame: bounds, resources: resources, editions: editions,
                                    selectedID: selected.id, invincibleByID: modes, launchCounts: [:])
        try captureNativeView(lobby, to: output, scale: scale)
    }

    private static func captureNativeView(_ view: NSView, to output: URL, scale: Int) throws {
        let bounds = view.bounds
        let window = NSWindow(contentRect: bounds, styleMask: [.borderless],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = view
        defer {
            window.contentView = nil
            window.close()
        }
        view.needsLayout = true
        view.layoutSubtreeIfNeeded()

        // Draw AppKit once into PDF, then rasterize at the requested pixel scale.
        // This does not depend on a display's backingScaleFactor or an ordered window.
        var vector = Data()
        view.effectiveAppearance.performAsCurrentDrawingAppearance {
            vector = view.dataWithPDF(inside: bounds)
        }
        let pixelSize = NSSize(width: bounds.width * CGFloat(scale),
                               height: bounds.height * CGFloat(scale))
        guard let provider = CGDataProvider(data: vector as CFData),
              let pdf = CGPDFDocument(provider), let page = pdf.page(at: 1),
              let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: Int(pixelSize.width), height: Int(pixelSize.height),
                                      bitsPerComponent: 8, bytesPerRow: 0, space: colorSpace,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw AppFailure("Could not create the offscreen native image.")
        }
        let pageBox = page.getBoxRect(.mediaBox)
        guard pageBox.width > 0, pageBox.height > 0 else {
            throw AppFailure("The native view produced an empty drawing.")
        }
        context.setFillColor(CGColor(red: 0.07, green: 0.065, blue: 0.06, alpha: 1))
        context.fill(CGRect(origin: .zero, size: pixelSize))
        context.scaleBy(x: pixelSize.width / pageBox.width, y: pixelSize.height / pageBox.height)
        context.translateBy(x: -pageBox.minX, y: -pageBox.minY)
        context.drawPDFPage(page)
        guard let image = context.makeImage() else {
            throw AppFailure("Could not rasterize the native view.")
        }
        let bitmap = NSBitmapImageRep(cgImage: image)
        bitmap.size = bounds.size
        guard let png = bitmap.representation(using: .png, properties: [:]) else {
            throw AppFailure("Could not encode the native view as PNG.")
        }
        try writePNG(png, to: output)
    }

    private static func writePNG(_ png: Data, to output: URL) throws {
        guard output.isFileURL else {
            throw AppFailure("The PNG output must be a local file path.")
        }
        try FileManager.default.createDirectory(at: output.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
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
            return "waiting for painted canvas (" + canvas.width + "x" + canvas.height +
                ", colors=" + colors.size + ", lit=" + litPixels + ")";
        } catch (error) {
            return "error: canvas cannot be read: " + String(error);
        }
        """
}
