import AppKit
import GameController
import WebKit

/// Presents the original movie and its bundled player without starting a web server.
@MainActor
final class OriginalGameView: WKWebView, WKNavigationDelegate {
    private static let startURL = URL(string: "duo-local://game/index.html")!
    private var inputSuppressed = false
    private let audioBridge: OriginalAudioBridge?
    private let isDiagnostic: Bool
    private var controllerTimer: Timer?
    private var diagnosticTimer: Timer?
    private var tickInFlight = false
    private var lastControllerMask: [Int] = [0,0]
    private var slots: [GCController?] = [nil,nil]

    init(frame: NSRect, resources: URL, offscreen: Bool = false, startMuted: Bool = false, edition: String = "boxhead") {
        let configuration = WKWebViewConfiguration()
        let process = ProcessInfo.processInfo
        let silent = offscreen || process.environment["DUO_SILENT"] == "1"
            || process.arguments.contains("--self-test") || process.arguments.contains("--player-snapshot") || process.arguments.contains("--self-test-lobby")
        isDiagnostic = offscreen || process.arguments.contains("--self-test") || process.arguments.contains("--player-snapshot") || process.arguments.contains("--self-test-lobby")
        if startMuted {
            configuration.userContentController.addUserScript(WKUserScript(
                source: "window.duoStartMuted = true;", injectionTime: .atDocumentStart, forMainFrameOnly: true
            ))
        }
        if silent {
            configuration.websiteDataStore = .nonPersistent()
            configuration.userContentController.addUserScript(WKUserScript(
                source: "window.duoSilent = true;", injectionTime: .atDocumentStart, forMainFrameOnly: true
            ))
        }
        if isDiagnostic {
            configuration.preferences.inactiveSchedulingPolicy = .none
            configuration.userContentController.addUserScript(WKUserScript(
                source: Self.diagnosticDisplay, injectionTime: .atDocumentStart, forMainFrameOnly: true
            ))
        }
        configuration.setURLSchemeHandler(BundledMovieFiles(root: resources), forURLScheme: "duo-local")
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        configuration.mediaTypesRequiringUserActionForPlayback = .all
        audioBridge = OriginalAudioBridge.install(in: configuration, resources: resources, silent: silent)
        super.init(frame: frame, configuration: configuration)
        navigationDelegate = self
        allowsBackForwardNavigationGestures = false
        autoresizingMask = [.width, .height]
        var route=URLComponents(url:Self.startURL,resolvingAgainstBaseURL:false)!
        route.queryItems=[URLQueryItem(name:"edition",value:edition)]
        load(URLRequest(url:route.url!))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("Use init(frame:resources:)")
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        if let previous = window {
            NotificationCenter.default.removeObserver(self, name: NSWindow.didBecomeKeyNotification, object: previous)
            NotificationCenter.default.removeObserver(self, name: NSWindow.didResignKeyNotification, object: previous)
        }
        controllerTimer?.invalidate()
        controllerTimer = nil
        lastControllerMask = [0,0]
        diagnosticTimer?.invalidate()
        diagnosticTimer = nil
        if newWindow == nil { audioBridge?.stop() }
        super.viewWillMove(toWindow: newWindow)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let window else { return }
        if isDiagnostic {
            // A never-ordered window has no display link. Drive its normal movie animation callbacks
            // from AppKit's run loop at real elapsed time, independent of WebKit's hidden-tab timers.
            let timer = Timer(timeInterval: 1.0 / 60.0, target: self,
                              selector: #selector(tickDiagnosticDisplay(_:)), userInfo: nil, repeats: true)
            RunLoop.main.add(timer, forMode: .common)
            diagnosticTimer = timer
            return
        }
        NotificationCenter.default.addObserver(self, selector: #selector(windowFocusChanged(_:)),
                                               name: NSWindow.didBecomeKeyNotification, object: window)
        NotificationCenter.default.addObserver(self, selector: #selector(windowFocusChanged(_:)),
                                               name: NSWindow.didResignKeyNotification, object: window)
        if window.isKeyWindow { windowFocusChanged() }
    }

    @objc private func tickDiagnosticDisplay(_ timer: Timer) {
        guard !isLoading, !tickInFlight else { return }
        tickInFlight = true
        evaluateJavaScript("void window.duoDisplayTick?.()") { [weak self] _, _ in
            self?.tickInFlight = false
        }
    }

    private static let diagnosticDisplay = """
        (() => {
            const callbacks = new Map();
            let next = 0;
            Object.defineProperties(document, {
                hidden: {get: () => false}, visibilityState: {get: () => "visible"}
            });
            window.requestAnimationFrame = callback => {
                const id = ++next;
                callbacks.set(id, callback);
                return id;
            };
            window.cancelAnimationFrame = id => callbacks.delete(id);
            window.duoDisplayTick = () => {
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

    @objc private func windowFocusChanged(_ notification: Notification? = nil) {
        controllerTimer?.invalidate()
        controllerTimer = nil
        lastControllerMask = [0,0]
        let focused = window?.isKeyWindow == true && !inputSuppressed
        evaluateJavaScript("void window.duoInput?.setFocus(\(focused))", completionHandler: nil)
        guard focused else { return }
        window?.makeFirstResponder(self)
        let timer = Timer(timeInterval: 1.0 / 60.0, target: self,
                          selector: #selector(sampleController(_:)), userInfo: nil, repeats: true)
        RunLoop.main.add(timer, forMode: .common)
        controllerTimer = timer
    }

    @objc private func sampleController(_ timer: Timer) {
        guard window?.isKeyWindow == true else { return }
        let pads = GCController.controllers().filter { $0.extendedGamepad != nil }
        for i in 0..<2 where !pads.contains(where: { $0 === slots[i] }) { slots[i] = nil }
        for pad in pads where !slots.contains(where: { $0 === pad }) {
            if let i = slots.firstIndex(where: { $0 == nil }) { slots[i] = pad }
        }
        let masks = slots.map { controller -> Int in
            guard let p = controller?.extendedGamepad else { return 0 }
            let x=p.leftThumbstick.xAxis.value, y=p.leftThumbstick.yAxis.value
            let bits=[p.dpad.left.isPressed || x < -0.4,p.dpad.right.isPressed || x > 0.4,
                      p.dpad.up.isPressed || y > 0.4,p.dpad.down.isPressed || y < -0.4,
                      p.buttonA.isPressed || p.buttonX.isPressed || p.rightTrigger.isPressed,
                      p.leftShoulder.isPressed,p.rightShoulder.isPressed,p.buttonMenu.isPressed]
            return bits.enumerated().reduce(0) { $1.element ? $0 | (1 << $1.offset) : $0 }
        }
        guard masks != lastControllerMask else { return }
        lastControllerMask = masks
        evaluateJavaScript("void window.duoInput?.setControllers(\(masks[0]),\(masks[1]))", completionHandler:nil)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        audioBridge?.stop()
        lastControllerMask = [0,0]
        reload()
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard action.targetFrame?.isMainFrame == true,
              let url = action.request.url,
              url.scheme == Self.startURL.scheme, url.host == Self.startURL.host,
              url.path == Self.startURL.path, url.port == nil, url.user == nil, url.password == nil else {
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
        let enumerator = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.isRegularFileKey],
                                                        options: [.skipsHiddenFiles])
        // Use literal bundle names even on case-insensitive volumes. The URL path never becomes a filesystem path.
        while let entry = enumerator?.nextObject() as? URL {
            guard let values = try? entry.resourceValues(forKeys: [.isRegularFileKey]),
                  values.isRegularFile == true, entry.path.hasPrefix(prefix) else { continue }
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
        guard method == "GET" || method == "HEAD", let url = request.url,
              url.scheme == "duo-local", url.host == "game", url.port == nil, url.user == nil, url.password == nil,
              let file = files[url.path(percentEncoded: false)] else {
            task.didFailWithError(URLError(.fileDoesNotExist))
            return
        }

        do {
            let data = try Data(contentsOf: file, options: .mappedIfSafe)
            let type = Self.contentTypes[file.pathExtension.lowercased()] ?? "application/octet-stream"
            var headers = ["Content-Type": type, "Content-Length": String(data.count),
                           "Access-Control-Allow-Origin": "*"]
            if file.pathExtension.lowercased() == "html" {
                // The runtime compiles bundled WASM, draws to canvas and may synthesize audio in a blob worker.
                headers["Content-Security-Policy"] = [
                    "default-src 'none'", "script-src duo-local: blob: 'unsafe-inline' 'wasm-unsafe-eval' 'unsafe-eval'",
                    "connect-src duo-local: blob: data:", "worker-src duo-local: blob:",
                    "style-src duo-local: 'unsafe-inline'", "img-src duo-local: blob: data:",
                    "font-src duo-local: data:", "media-src duo-local: blob: data:", "base-uri 'none'",
                    "frame-src 'none'", "form-action 'none'"
                ].joined(separator: "; ")
            }
            guard let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: headers) else {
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
        // All callbacks are synchronous on the main actor. There is no outstanding operation to cancel.
    }

    private static let contentTypes = [
        "html": "text/html; charset=utf-8", "js": "text/javascript", "mjs": "text/javascript", "json": "application/json",
        "css": "text/css", "wasm": "application/wasm", "swf": "application/x-shockwave-flash",
        "png": "image/png", "jpg": "image/jpeg", "jpeg": "image/jpeg", "webp": "image/webp",
        "gif": "image/gif", "svg": "image/svg+xml", "woff": "font/woff", "woff2": "font/woff2",
        "ttf": "font/ttf", "mp3": "audio/mpeg", "ogg": "audio/ogg"
    ]
}
