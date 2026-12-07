import AppKit
import GameController
import TankCore
import WebKit

/// Hosts either a real original Flash SWF (via offline Ruffle WASM) or a real original NES ROM
/// (via offline JSNES) inside a strictly offline WKWebView backed by `tank-local://`.
@MainActor
final class OriginalGameView: WKWebView, WKNavigationDelegate {
    private static let startURL = URL(string: "tank-local://game/index.html")!
    let game: TankGame
    let mode: TankPlayMode
    private var inputSuppressed = false
    private let audioBridge: OriginalAudioBridge?
    private let isDiagnostic: Bool
    private var controllerTimer: Timer?
    private var diagnosticTimer: Timer?
    private var tickInFlight = false
    private var controllerSlots: [GCController?] = [nil, nil, nil]
    private var lastControllerMasks: [UInt16] = [0, 0, 0]

    init(
        frame: NSRect,
        resources: URL,
        offscreen: Bool = false,
        game: TankGame,
        mode: TankPlayMode = .original,
        startMuted: Bool = false
    ) {
        self.game = game
        self.mode = mode
        let configuration = WKWebViewConfiguration()
        let process = ProcessInfo.processInfo
        let silent = offscreen
            || process.environment["TANK_SILENT"] == "1"
            || process.arguments.contains("--self-test")
            || process.arguments.contains("--player-snapshot")
            || process.arguments.contains("--self-test-lobby")
        isDiagnostic = offscreen
            || process.arguments.contains("--self-test")
            || process.arguments.contains("--player-snapshot")
            || process.arguments.contains("--self-test-lobby")

        if startMuted {
            configuration.userContentController.addUserScript(WKUserScript(
                source: "window.tankStartMuted = true;",
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            ))
        }
        if silent {
            configuration.websiteDataStore = .nonPersistent()
            configuration.userContentController.addUserScript(WKUserScript(
                source: "window.tankSilent = true;",
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            ))
        }
        if isDiagnostic {
            configuration.preferences.inactiveSchedulingPolicy = .none
            configuration.userContentController.addUserScript(WKUserScript(
                source: Self.diagnosticDisplay,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            ))
        }

        configuration.setURLSchemeHandler(BundledGameFiles(root: resources), forURLScheme: "tank-local")
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        configuration.mediaTypesRequiringUserActionForPlayback = .all
        audioBridge = OriginalAudioBridge.install(in: configuration, resources: resources, silent: silent)

        super.init(frame: frame, configuration: configuration)
        navigationDelegate = self
        allowsBackForwardNavigationGestures = false
        autoresizingMask = [.width, .height]

        var route = URLComponents(url: Self.startURL, resolvingAgainstBaseURL: false)!
        route.queryItems = [
            URLQueryItem(name: "game", value: game.id),
            URLQueryItem(name: "mode", value: mode.rawValue)
        ]
        load(URLRequest(url: route.url!))
    }

    convenience init(
        frame: NSRect,
        resources: URL,
        offscreen: Bool = false,
        game: TankGame,
        godMode: Bool,
        startMuted: Bool = false
    ) {
        self.init(
            frame: frame,
            resources: resources,
            offscreen: offscreen,
            game: game,
            mode: godMode ? .god : .original,
            startMuted: startMuted
        )
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("Use init(frame:resources:game:mode:)")
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        if let previous = window {
            NotificationCenter.default.removeObserver(self, name: NSWindow.didBecomeKeyNotification, object: previous)
            NotificationCenter.default.removeObserver(self, name: NSWindow.didResignKeyNotification, object: previous)
        }
        controllerTimer?.invalidate()
        controllerTimer = nil
        lastControllerMasks = [0, 0, 0]
        diagnosticTimer?.invalidate()
        diagnosticTimer = nil
        if newWindow == nil {
            audioBridge?.stop()
        }
        super.viewWillMove(toWindow: newWindow)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let window else { return }
        if isDiagnostic {
            // An unordered offscreen window has no display link; pump rAF at 60Hz from the main run loop.
            let timer = Timer(
                timeInterval: 1.0 / 60.0,
                target: self,
                selector: #selector(tickDiagnosticDisplay(_:)),
                userInfo: nil,
                repeats: true
            )
            RunLoop.main.add(timer, forMode: .common)
            diagnosticTimer = timer
            return
        }
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(windowFocusChanged(_:)),
            name: NSWindow.didBecomeKeyNotification,
            object: window
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(windowFocusChanged(_:)),
            name: NSWindow.didResignKeyNotification,
            object: window
        )
        if window.isKeyWindow {
            windowFocusChanged()
        }
    }

    @objc private func tickDiagnosticDisplay(_ timer: Timer) {
        guard !isLoading, !tickInFlight else { return }
        tickInFlight = true
        evaluateJavaScript("void window.tankDisplayTick?.()") { [weak self] _, _ in
            self?.tickInFlight = false
        }
    }

    private static let diagnosticDisplay = """
        (() => {
            const callbacks = new Map();
            let next = 0;
            Object.defineProperties(document, {
                hidden: {get: () => false},
                visibilityState: {get: () => "visible"}
            });
            window.requestAnimationFrame = callback => {
                const id = ++next;
                callbacks.set(id, callback);
                return id;
            };
            window.cancelAnimationFrame = id => callbacks.delete(id);
            window.tankDisplayTick = () => {
                const time = performance.now();
                for (const id of Array.from(callbacks.keys())) {
                    const callback = callbacks.get(id);
                    if (!callback) continue;
                    callbacks.delete(id);
                    callback.call(window, time);
                }
            };
        })();
        """

    func setNativeInputSuppressed(_ suppressed: Bool) {
        inputSuppressed = suppressed
        windowFocusChanged()
    }

    func setMuted(_ muted: Bool) {
        evaluateJavaScript("void window.tankHost?.setMuted(\(muted ? "true" : "false"))", completionHandler: nil)
    }

    func restartGame() {
        evaluateJavaScript("void window.tankHost?.restart()", completionHandler: nil)
    }

    func sendKey(_ key: String) {
        let escaped = key
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "'", with: "\\'")
        evaluateJavaScript("void window.tankHost?.key?.('\(escaped)')", completionHandler: nil)
    }

    @objc private func windowFocusChanged(_ notification: Notification? = nil) {
        controllerTimer?.invalidate()
        controllerTimer = nil
        lastControllerMasks = [0, 0, 0]
        let focused = window?.isKeyWindow == true
        evaluateJavaScript("void window.tankInput?.setFocus(\(focused ? "true" : "false"))", completionHandler: nil)
        if inputSuppressed {
            evaluateJavaScript("void window.tankInput?.releaseAll()", completionHandler: nil)
        }
        guard focused, !inputSuppressed else { return }
        window?.makeFirstResponder(self)
        let timer = Timer(
            timeInterval: 1.0 / 60.0,
            target: self,
            selector: #selector(sampleControllers(_:)),
            userInfo: nil,
            repeats: true
        )
        RunLoop.main.add(timer, forMode: .common)
        controllerTimer = timer
    }

    /// GameController mask per player, with the high four bits reserved for the right stick,
    /// matching OriginalPlayer/gamepad.js:
    /// bit 0: Left, 1: Right, 2: Up, 3: Down, 4: Primary (A/X), 5: Secondary (B/Y),
    /// bit 6: Start/Pause (Menu), 7: Select (Options), 8: L1, 9: R1, 10: R2, 11: L2.
    @objc private func sampleControllers(_ timer: Timer) {
        guard window?.isKeyWindow == true else { return }
        let controllers = GCController.controllers().filter { $0.extendedGamepad != nil }
        for index in controllerSlots.indices where !controllers.contains(where: { $0 === controllerSlots[index] }) {
            controllerSlots[index] = nil
        }
        for pad in controllers where !controllerSlots.contains(where: { $0 === pad }) {
            if let index = controllerSlots.firstIndex(where: { $0 == nil }) { controllerSlots[index] = pad }
        }
        for playerIndex in controllerSlots.indices {
            var mask: UInt16 = 0
            if let pad = controllerSlots[playerIndex]?.extendedGamepad {
                let x = pad.leftThumbstick.xAxis.value
                let y = pad.leftThumbstick.yAxis.value
                let buttons: [Bool] = [
                    pad.dpad.left.isPressed || x < -0.4,
                    pad.dpad.right.isPressed || x > 0.4,
                    pad.dpad.up.isPressed || y > 0.4,
                    pad.dpad.down.isPressed || y < -0.4,
                    pad.buttonA.isPressed || pad.buttonX.isPressed,
                    pad.buttonB.isPressed || pad.buttonY.isPressed,
                    pad.buttonMenu.isPressed,
                    pad.buttonOptions?.isPressed ?? false,
                    pad.leftShoulder.isPressed,
                    pad.rightShoulder.isPressed,
                    pad.rightTrigger.isPressed,
                    pad.leftTrigger.isPressed,
                    pad.rightThumbstick.xAxis.value < -0.3, pad.rightThumbstick.xAxis.value > 0.3,
                    pad.rightThumbstick.yAxis.value > 0.3, pad.rightThumbstick.yAxis.value < -0.3
                ]
                for (bit, pressed) in buttons.enumerated() where pressed {
                    mask |= UInt16(1) << bit
                }
            }
            if mask != lastControllerMasks[playerIndex] {
                lastControllerMasks[playerIndex] = mask
                evaluateJavaScript("void window.tankInput?.setController(\(playerIndex), \(mask))", completionHandler: nil)
            }
        }
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        audioBridge?.stop()
        lastControllerMasks = [0, 0, 0]
        reload()
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard action.targetFrame?.isMainFrame == true,
              let url = action.request.url,
              url.scheme == Self.startURL.scheme,
              url.host == Self.startURL.host,
              url.path == Self.startURL.path,
              url.port == nil,
              url.user == nil,
              url.password == nil else {
            return .cancel
        }
        return .allow
    }
}

@MainActor
private final class BundledGameFiles: NSObject, WKURLSchemeHandler {
    private let files: [String: URL]

    init(root: URL) {
        let resolvedRoot = root.standardizedFileURL.resolvingSymlinksInPath()
        let prefix = resolvedRoot.path.hasSuffix("/") ? resolvedRoot.path : resolvedRoot.path + "/"
        var index: [String: URL] = [:]
        let enumerator = FileManager.default.enumerator(
            at: resolvedRoot,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        )
        while let entry = enumerator?.nextObject() as? URL {
            guard let values = try? entry.resourceValues(forKeys: [.isRegularFileKey]),
                  values.isRegularFile == true,
                  entry.path.hasPrefix(prefix) else { continue }
            let target = entry.resolvingSymlinksInPath()
            guard target.path.hasPrefix(prefix) else { continue }
            index["/" + String(entry.path.dropFirst(prefix.count))] = target
        }
        files = index
        super.init()
    }

    func webView(_ webView: WKWebView, start task: any WKURLSchemeTask) {
        let request = task.request
        let method = request.httpMethod ?? "GET"
        guard method == "GET" || method == "HEAD",
              let url = request.url,
              url.scheme == "tank-local",
              url.host == "game",
              url.port == nil,
              url.user == nil,
              url.password == nil,
              let file = files[url.path(percentEncoded: false)] else {
            task.didFailWithError(URLError(.fileDoesNotExist))
            return
        }

        do {
            let data = try Data(contentsOf: file, options: .mappedIfSafe)
            let ext = file.pathExtension.lowercased()
            let contentType = Self.contentTypes[ext] ?? "application/octet-stream"
            var headers = [
                "Content-Type": contentType,
                "Content-Length": String(data.count),
                "Access-Control-Allow-Origin": "*"
            ]
            if ext == "html" {
                headers["Content-Security-Policy"] = [
                    "default-src 'none'",
                    "script-src tank-local: blob: 'unsafe-inline' 'wasm-unsafe-eval' 'unsafe-eval'",
                    "connect-src tank-local: blob: data:",
                    "worker-src tank-local: blob:",
                    "style-src tank-local: 'unsafe-inline'",
                    "img-src tank-local: blob: data:",
                    "font-src tank-local: data:",
                    "media-src tank-local: blob: data:",
                    "base-uri 'none'",
                    "frame-src 'none'",
                    "form-action 'none'"
                ].joined(separator: "; ")
            }
            guard let response = HTTPURLResponse(
                url: url,
                statusCode: 200,
                httpVersion: "HTTP/1.1",
                headerFields: headers
            ) else {
                task.didFailWithError(URLError(.badServerResponse))
                return
            }
            task.didReceive(response)
            if method == "GET" {
                task.didReceive(data)
            }
            task.didFinish()
        } catch {
            task.didFailWithError(error)
        }
    }

    func webView(_ webView: WKWebView, stop task: any WKURLSchemeTask) {
        // Synchronous delivery on the main actor; nothing to cancel.
    }

    private static let contentTypes: [String: String] = [
        "html": "text/html; charset=utf-8",
        "js": "text/javascript; charset=utf-8",
        "mjs": "text/javascript; charset=utf-8",
        "cjs": "text/javascript; charset=utf-8",
        "json": "application/json; charset=utf-8",
        "css": "text/css; charset=utf-8",
        "wasm": "application/wasm",
        "swf": "application/x-shockwave-flash",
        "nes": "application/octet-stream",
        "png": "image/png",
        "jpg": "image/jpeg",
        "jpeg": "image/jpeg",
        "webp": "image/webp",
        "gif": "image/gif",
        "svg": "image/svg+xml",
        "woff": "font/woff",
        "woff2": "font/woff2",
        "ttf": "font/ttf",
        "mp3": "audio/mpeg",
        "ogg": "audio/ogg",
        "wav": "audio/wav"
    ]
}
