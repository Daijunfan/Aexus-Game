import AppKit
import AVFoundation
import GameController
import WebKit

/// Displays a catalog-selected original SWF through the bundled Ruffle player.
@MainActor
final class OriginalGameView: WKWebView, WKNavigationDelegate {
    private static let startURL = URL(string: "mario-local://game/index.html")!

    private var inputSuppressed = false
    private var desiredPaused = false
    private var desiredMuted = false
    private let audioBridge: MarioAudioBridge?
    private let isDiagnostic: Bool
    private var controllerTimer: Timer?
    private var diagnosticTimer: Timer?
    private var tickInFlight = false
    private var shutdownCalled = false
    private var lastControllerMasks: [UInt16] = [0, 0]

    init(
        frame: NSRect,
        resources: URL,
        offscreen: Bool = false,
        edition: String,
        invincible: Bool,
        startMuted: Bool
    ) {
        let configuration = WKWebViewConfiguration()
        let process = ProcessInfo.processInfo
        let silent = offscreen
            || process.environment["MARIO_COMBAT_SILENT"] == "1"
            || process.environment["MARIO_SILENT"] == "1"
            || process.arguments.contains("--self-test")
            || process.arguments.contains("--self-test-all")
            || process.arguments.contains("--player-snapshot")
        isDiagnostic = offscreen
            || process.arguments.contains("--self-test")
            || process.arguments.contains("--self-test-all")
            || process.arguments.contains("--player-snapshot")

        if startMuted || silent {
            configuration.userContentController.addUserScript(WKUserScript(
                source: "window.marioStartMuted = true;",
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            ))
        }
        if silent {
            configuration.websiteDataStore = .nonPersistent()
            configuration.userContentController.addUserScript(WKUserScript(
                source: "window.marioSilent = true;",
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

        configuration.setURLSchemeHandler(BundledMovieFiles(root: resources), forURLScheme: "mario-local")
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        configuration.mediaTypesRequiringUserActionForPlayback = .all
        desiredMuted = startMuted || silent
        audioBridge = MarioAudioBridge.install(in: configuration, resources: resources, silent: silent)

        super.init(frame: frame, configuration: configuration)
        navigationDelegate = self
        allowsBackForwardNavigationGestures = false
        autoresizingMask = [.width, .height]

        var route = URLComponents(url: Self.startURL, resolvingAgainstBaseURL: false)!
        route.queryItems = [
            URLQueryItem(name: "edition", value: edition),
            URLQueryItem(name: "mode", value: invincible ? "invincible" : "original")
        ]
        load(URLRequest(url: route.url!))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("Use init(frame:resources:offscreen:edition:invincible:startMuted:)")
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        if let previous = window {
            NotificationCenter.default.removeObserver(self, name: NSWindow.didBecomeKeyNotification, object: previous)
            NotificationCenter.default.removeObserver(self, name: NSWindow.didResignKeyNotification, object: previous)
        }
        controllerTimer?.invalidate()
        controllerTimer = nil
        diagnosticTimer?.invalidate()
        diagnosticTimer = nil
        lastControllerMasks = [0, 0]
        if newWindow == nil {
            releaseNativeInput()
            audioBridge?.stop()
        }
        super.viewWillMove(toWindow: newWindow)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard !shutdownCalled, let window else { return }
        if isDiagnostic {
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
        if window.isKeyWindow { windowFocusChanged() }
    }

    @objc private func tickDiagnosticDisplay(_ timer: Timer) {
        guard !shutdownCalled, !isLoading, !tickInFlight else { return }
        tickInFlight = true
        evaluateJavaScript("void window.marioDisplayTick?.()") { [weak self] _, _ in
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
            window.marioDisplayTick = () => {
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
        guard !shutdownCalled else { return }
        inputSuppressed = suppressed
        windowFocusChanged()
    }

    func setPaused(_ paused: Bool) {
        guard !shutdownCalled else { return }
        desiredPaused = paused
        let value = paused ? "true" : "false"
        evaluateJavaScript(
            "window.marioDesiredPaused = \(value); if (window.marioHost?.ready) window.marioHost.setPaused(\(value));",
            completionHandler: nil
        )
    }

    func setMuted(_ muted: Bool) {
        guard !shutdownCalled else { return }
        desiredMuted = muted
        let value = muted ? "true" : "false"
        evaluateJavaScript(
            "window.marioDesiredMuted = \(value); if (window.marioHost?.ready) window.marioHost.setMuted(\(value));",
            completionHandler: nil
        )
    }

    func restart() {
        guard !shutdownCalled else { return }
        releaseNativeInput()
        audioBridge?.stop()
        evaluateJavaScript("void window.marioHost?.restart()", completionHandler: nil)
    }

    func releaseInput() {
        guard !shutdownCalled else { return }
        releaseNativeInput()
    }

    func shutdown() {
        guard !shutdownCalled else { return }
        shutdownCalled = true
        controllerTimer?.invalidate()
        controllerTimer = nil
        diagnosticTimer?.invalidate()
        diagnosticTimer = nil
        if let window {
            NotificationCenter.default.removeObserver(self, name: NSWindow.didBecomeKeyNotification, object: window)
            NotificationCenter.default.removeObserver(self, name: NSWindow.didResignKeyNotification, object: window)
        }
        releaseNativeInput()
        audioBridge?.beginShutdown()
        let closePlayer = """
            window.marioAudioClosed = true;
            window.marioHost?.setMuted(true);
            window.marioHost?.setPaused(true);
            window.marioInput?.releaseAll();
            """
        let bridge = audioBridge
        evaluateJavaScript(closePlayer) { [weak self, bridge] _, error in
            Task { @MainActor in
                if error == nil {
                    bridge?.finishShutdown()
                    self?.navigationDelegate = nil
                }
                // If WebKit cannot execute the close script, keep the installed
                // handler in its drop-only state; removing it could trigger the
                // JS bridge's WebAudio fallback before the page is silenced.
                self?.stopLoading()
            }
        }
    }

    func cleanup() {
        shutdown()
    }

    private func releaseNativeInput() {
        evaluateJavaScript("void window.marioInput?.releaseAll()", completionHandler: nil)
        lastControllerMasks = [0, 0]
    }

    @objc private func windowFocusChanged(_ notification: Notification? = nil) {
        guard !shutdownCalled else { return }
        controllerTimer?.invalidate()
        controllerTimer = nil
        lastControllerMasks = [0, 0]
        let focused = window?.isKeyWindow == true && !inputSuppressed
        evaluateJavaScript("void window.marioInput?.setFocus(\(focused))", completionHandler: nil)
        guard focused else {
            releaseNativeInput()
            return
        }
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

    @objc private func sampleControllers(_ timer: Timer) {
        guard !shutdownCalled, window?.isKeyWindow == true, !inputSuppressed else { return }
        let controllers = Array(GCController.controllers().prefix(2))
        var masks: [UInt16] = [0, 0]
        for playerIndex in 0..<2 {
            var mask: UInt16 = 0
            if controllers.indices.contains(playerIndex),
               let pad = controllers[playerIndex].extendedGamepad {
                let x = pad.leftThumbstick.xAxis.value
                let y = pad.leftThumbstick.yAxis.value
                let aimX = pad.rightThumbstick.xAxis.value
                let aimY = pad.rightThumbstick.yAxis.value
                let deltaX = abs(aimX) > 0.12 ? Double(aimX) * 10.0 : 0
                let deltaY = abs(aimY) > 0.12 ? Double(-aimY) * 10.0 : 0
                evaluateJavaScript(
                    "void window.marioInput?.movePointer(\(deltaX), \(deltaY), \(playerIndex))",
                    completionHandler: nil
                )
                let buttons = [
                    pad.dpad.left.isPressed || x < -0.4,
                    pad.dpad.right.isPressed || x > 0.4,
                    pad.dpad.up.isPressed || y > 0.4,
                    pad.dpad.down.isPressed || y < -0.4,
                    pad.buttonX.isPressed,
                    pad.buttonY.isPressed || pad.buttonB.isPressed,
                    pad.buttonMenu.isPressed,
                    pad.buttonA.isPressed,
                    pad.leftShoulder.isPressed,
                    pad.rightShoulder.isPressed,
                    pad.rightTrigger.isPressed,
                    pad.leftTrigger.isPressed,
                    pad.rightThumbstickButton?.isPressed == true
                ]
                for (index, pressed) in buttons.enumerated() where pressed {
                    mask |= UInt16(1) << index
                }
            } else {
                evaluateJavaScript(
                    "void window.marioInput?.movePointer(0, 0, \(playerIndex))",
                    completionHandler: nil
                )
            }
            masks[playerIndex] = mask
        }
        if masks != lastControllerMasks {
            lastControllerMasks = masks
            evaluateJavaScript("void window.marioInput?.setControllers([\(masks[0]), \(masks[1])])", completionHandler: nil)
        }
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        if shutdownCalled {
            audioBridge?.finishShutdown()
            stopLoading()
            navigationDelegate = nil
            return
        }
        audioBridge?.stop()
        releaseNativeInput()
        reload()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard !shutdownCalled else { return }
        // Offscreen diagnostics deliberately run without a key window.
        guard !isDiagnostic else { return }
        // The first window-focus notification can precede page-script installation.
        windowFocusChanged()

        let muted = desiredMuted ? "true" : "false"
        let paused = desiredPaused ? "true" : "false"
        let restoreState = """
            (() => {
                window.marioDesiredMuted = \(muted);
                window.marioDesiredPaused = \(paused);
                const apply = () => {
                    const host = window.marioHost;
                    if (!host || !host.ready) return false;
                    host.setMuted(Boolean(window.marioDesiredMuted));
                    host.setPaused(Boolean(window.marioDesiredPaused));
                    return true;
                };
                if (!apply()) window.addEventListener("mariohostready", apply, {once: true});
            })();
            """
        evaluateJavaScript(restoreState, completionHandler: nil)
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor action: WKNavigationAction
    ) async -> WKNavigationActionPolicy {
        guard !shutdownCalled,
              action.targetFrame?.isMainFrame == true,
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
private final class BundledMovieFiles: NSObject, WKURLSchemeHandler {
    private let files: [String: URL]

    init(root: URL) {
        let root = root.standardizedFileURL.resolvingSymlinksInPath()
        let prefix = root.path.hasSuffix("/") ? root.path : root.path + "/"
        var index: [String: URL] = [:]
        let enumerator = FileManager.default.enumerator(
            at: root,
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
              url.scheme == "mario-local",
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
            let type = Self.contentTypes[file.pathExtension.lowercased()] ?? "application/octet-stream"
            var headers = [
                "Content-Type": type,
                "Content-Length": String(data.count),
                "Access-Control-Allow-Origin": "*"
            ]
            if file.pathExtension.lowercased() == "html" {
                headers["Content-Security-Policy"] = [
                    "default-src 'none'",
                    "script-src mario-local: blob: 'unsafe-inline' 'wasm-unsafe-eval' 'unsafe-eval'",
                    "connect-src mario-local: blob: data:",
                    "worker-src mario-local: blob:",
                    "style-src mario-local: 'unsafe-inline'",
                    "img-src mario-local: blob: data:",
                    "font-src mario-local: data:",
                    "media-src mario-local: blob: data:",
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
            if method == "GET" { task.didReceive(data) }
            task.didFinish()
        } catch {
            task.didFailWithError(error)
        }
    }

    func webView(_ webView: WKWebView, stop task: any WKURLSchemeTask) {
        // Scheme responses are delivered synchronously; there is no outstanding I/O to cancel.
    }

    private static let contentTypes = [
        "html": "text/html; charset=utf-8",
        "js": "text/javascript",
        "mjs": "text/javascript",
        "json": "application/json",
        "css": "text/css",
        "wasm": "application/wasm",
        "swf": "application/x-shockwave-flash",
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
        "ogg": "audio/ogg"
    ]
}
