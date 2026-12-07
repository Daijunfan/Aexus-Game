import AppKit
import GameController
import WebKit

private final class WeakScriptMessageProxy: NSObject, WKScriptMessageHandler {
    weak var target: WKScriptMessageHandler?
    init(_ target: WKScriptMessageHandler) { self.target = target }
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(controller, didReceive: message)
    }
}

/// Hosts the offline Ruffle WASM player and single controllable live.swf (2008 Nitrome Mutiny)
/// inside WKWebView via mutiny-local:// with a zero-reload JS <-> AVM1 ExternalInterface bridge.
@MainActor
final class OriginalGameView: WKWebView, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
    private static let startURL = URL(string: "mutiny-local://game/index.html")!
    private static let stateMessageName = "mutinyState"

    private let audioBridge: OriginalAudioBridge?
    private let isDiagnostic: Bool
    private var controllerTimer: Timer?
    private var diagnosticTimer: Timer?
    private var tickInFlight = false
    private var lastControllerMask: UInt16 = 0

    var onLiveStateChanged: ((MutinyLiveState) -> Void)?
    private(set) var liveState = MutinyLiveState()

    init(
        frame: NSRect,
        resources: URL,
        offscreen: Bool = false,
        options: MutinyLaunchOptions = try! MutinyLaunchOptions([]),
        startMuted: Bool = false
    ) {
        let configuration = WKWebViewConfiguration()
        let process = ProcessInfo.processInfo
        let silent = offscreen || process.environment["MUTINY_SILENT"] == "1"
            || process.arguments.contains("--self-test")
            || process.arguments.contains("--player-snapshot")
            || process.arguments.contains("--guide-snapshot")
            || process.arguments.contains("--window-snapshot")
        isDiagnostic = offscreen
            || process.arguments.contains("--self-test")
            || process.arguments.contains("--player-snapshot")
            || process.arguments.contains("--window-snapshot")

        // Keep WebKit & Ruffle ticking smoothly even when auxiliary non-activating panels are interacted with
        configuration.preferences.inactiveSchedulingPolicy = .none

        if startMuted {
            configuration.userContentController.addUserScript(WKUserScript(
                source: "window.mutinyStartMuted = true;", injectionTime: .atDocumentStart, forMainFrameOnly: true
            ))
        }
        if silent {
            configuration.websiteDataStore = .nonPersistent()
            configuration.userContentController.addUserScript(WKUserScript(
                source: "window.mutinySilent = true;", injectionTime: .atDocumentStart, forMainFrameOnly: true
            ))
        }
        if isDiagnostic {
            configuration.userContentController.addUserScript(WKUserScript(
                source: Self.diagnosticDisplay, injectionTime: .atDocumentStart, forMainFrameOnly: true
            ))
        }

        configuration.setURLSchemeHandler(BundledMovieFiles(root: resources), forURLScheme: "mutiny-local")
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        configuration.mediaTypesRequiringUserActionForPlayback = .all
        audioBridge = OriginalAudioBridge.install(in: configuration, resources: resources, silent: silent)

        super.init(frame: frame, configuration: configuration)
        configuration.userContentController.add(WeakScriptMessageProxy(self), name: Self.stateMessageName)
        navigationDelegate = self
        uiDelegate = self
        allowsBackForwardNavigationGestures = false
        autoresizingMask = [.width, .height]

        var route = URLComponents(url: Self.startURL, resolvingAgainstBaseURL: false)!
        var items: [URLQueryItem] = [URLQueryItem(name: "mode", value: options.mode.rawValue)]
        if options.startInfHP { items.append(URLQueryItem(name: "infHP", value: "1")) }
        if options.startInfAmmo { items.append(URLQueryItem(name: "infAmmo", value: "1")) }
        if options.startUnlockAll { items.append(URLQueryItem(name: "unlockAll", value: "1")) }
        if let startLevel = options.startLevel {
            items.append(URLQueryItem(name: "level", value: String(startLevel)))
        }
        route.queryItems = items
        load(URLRequest(url: route.url!))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("Use init(frame:resources:)")
    }

    nonisolated func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        Task { @MainActor [weak self] in
            guard let self, message.name == Self.stateMessageName else { return }
            self.ingestJSState(message.body)
        }
    }

    private func ingestJSState(_ raw: Any) {
        guard JSONSerialization.isValidJSONObject(raw),
              let data = try? JSONSerialization.data(withJSONObject: raw),
              let decoded = try? JSONDecoder().decode(MutinyLiveState.self, from: data) else {
            return
        }
        liveState = decoded
        onLiveStateChanged?(decoded)
    }

    func toggleInfiniteHealth() {
        evaluateJavaScript("void window.mutinyHost?.toggleInfiniteHealth()", completionHandler: nil)
    }

    func toggleInfiniteAmmo() {
        evaluateJavaScript("void window.mutinyHost?.toggleInfiniteAmmo()", completionHandler: nil)
    }

    func toggleGodCombo() {
        evaluateJavaScript("void window.mutinyHost?.toggleGodMode()", completionHandler: nil)
    }

    func toggleAllLevelsUnlocked() {
        evaluateJavaScript("void window.mutinyHost?.toggleAllLevelsUnlocked()", completionHandler: nil)
    }

    func setMuted(_ muted: Bool) {
        evaluateJavaScript("void window.mutinyHost?.setMuted(\(muted))", completionHandler: nil)
    }

    func jumpTo(_ target: String) {
        let escaped = target.replacingOccurrences(of: "'", with: "")
        evaluateJavaScript("void window.mutinyHost?.jumpTo('\(escaped)')", completionHandler: nil)
    }

    func replayCurrentStageZeroReload() {
        if liveState.frame == 120 && (1...33).contains(liveState.level) {
            jumpTo(String(liveState.level))
        } else {
            jumpTo("map1p")
        }
    }

    func restartFullSession() {
        evaluateJavaScript("void window.mutinyHost?.restart()", completionHandler: nil)
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        if let previous = window {
            NotificationCenter.default.removeObserver(self, name: NSWindow.didBecomeKeyNotification, object: previous)
            NotificationCenter.default.removeObserver(self, name: NSWindow.didResignKeyNotification, object: previous)
        }
        controllerTimer?.invalidate()
        controllerTimer = nil
        lastControllerMask = 0
        diagnosticTimer?.invalidate()
        diagnosticTimer = nil
        if newWindow == nil {
            configuration.userContentController.removeScriptMessageHandler(forName: Self.stateMessageName)
            audioBridge?.stop()
        }
        super.viewWillMove(toWindow: newWindow)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let window else { return }
        if isDiagnostic {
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
        evaluateJavaScript("void window.mutinyDisplayTick?.()") { [weak self] _, _ in
            self?.tickInFlight = false
        }
    }

    private static let diagnosticDisplay = """
        (() => {
            const callbacks = new Map();
            let next = 0;
            Object.defineProperties(document, {
                hidden: { get: () => false },
                visibilityState: { get: () => "visible" }
            });
            window.requestAnimationFrame = callback => {
                const id = ++next;
                callbacks.set(id, callback);
                return id;
            };
            window.cancelAnimationFrame = id => callbacks.delete(id);
            window.mutinyDisplayTick = () => {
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

    @objc private func windowFocusChanged(_ notification: Notification? = nil) {
        controllerTimer?.invalidate()
        controllerTimer = nil
        lastControllerMask = 0
        let focused = window?.isKeyWindow == true
        // Never suspends Ruffle — only releases held keys when unfocused!
        evaluateJavaScript("void window.mutinyInput?.setFocus(\(focused))", completionHandler: nil)
        guard focused else { return }
        window?.makeFirstResponder(self)
        let timer = Timer(timeInterval: 1.0 / 60.0, target: self,
                          selector: #selector(sampleController(_:)), userInfo: nil, repeats: true)
        RunLoop.main.add(timer, forMode: .common)
        controllerTimer = timer
    }

    @objc private func sampleController(_ timer: Timer) {
        var mask: UInt16 = 0
        for controller in GCController.controllers() {
            guard let pad = controller.extendedGamepad else { continue }
            let lx = pad.leftThumbstick.xAxis.value
            let ly = pad.leftThumbstick.yAxis.value
            let rx = pad.rightThumbstick.xAxis.value
            let ry = pad.rightThumbstick.yAxis.value
            let buttons = [
                pad.dpad.left.isPressed || lx < -0.4 || rx < -0.4,
                pad.dpad.right.isPressed || lx > 0.4 || rx > 0.4,
                pad.dpad.up.isPressed || ly > 0.4 || ry > 0.4,
                pad.dpad.down.isPressed || ly < -0.4 || ry < -0.4
            ]
            for (index, pressed) in buttons.enumerated() where pressed { mask |= UInt16(1) << index }
        }
        guard mask != lastControllerMask else { return }
        lastControllerMask = mask
        evaluateJavaScript("void window.mutinyInput?.setController(\(mask))", completionHandler: nil)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        audioBridge?.stop()
        lastControllerMask = 0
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

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        nil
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
              url.scheme == "mutiny-local", url.host == "game", url.port == nil, url.user == nil, url.password == nil,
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
                    "script-src mutiny-local: blob: 'unsafe-inline' 'wasm-unsafe-eval' 'unsafe-eval'",
                    "connect-src mutiny-local: blob: data:",
                    "worker-src mutiny-local: blob:",
                    "style-src mutiny-local: 'unsafe-inline'",
                    "img-src mutiny-local: blob: data:",
                    "font-src mutiny-local: data:",
                    "media-src mutiny-local: blob: data:",
                    "base-uri 'none'",
                    "frame-src 'none'",
                    "form-action 'none'"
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

    func webView(_ webView: WKWebView, stop task: any WKURLSchemeTask) {}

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
        "txt": "text/plain; charset=utf-8"
    ]
}
