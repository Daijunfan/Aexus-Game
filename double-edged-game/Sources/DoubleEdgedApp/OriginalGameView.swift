import AppKit
import DoubleEdgedCore
import GameController
import WebKit

private final class DoubleEdgedBundleSchemeHandler: NSObject, WKURLSchemeHandler {
    static let scheme = "doubleedged-local"
    static let entryURL = URL(string: "doubleedged-local://game/index.html")!

    private let root: URL

    init(root: URL) {
        self.root = root.standardizedFileURL
    }

    func webView(_ webView: WKWebView, start urlSchemeTask: any WKURLSchemeTask) {
        guard let url = urlSchemeTask.request.url else {
            urlSchemeTask.didFailWithError(URLError(.badURL))
            return
        }
        let rawPath = url.path.isEmpty || url.path == "/" ? "/index.html" : url.path
        let candidate = root.appendingPathComponent(String(rawPath.dropFirst())).standardizedFileURL
        guard candidate.path.hasPrefix(root.path + "/"),
              let data = try? Data(contentsOf: candidate) else {
            urlSchemeTask.didFailWithError(URLError(.fileDoesNotExist))
            return
        }

        let headers: [String: String] = [
            "Content-Type": Self.mimeType(for: candidate.pathExtension),
            "Content-Length": String(data.count),
            "Cache-Control": "no-store",
            "Content-Security-Policy": "default-src 'none'; script-src 'self' 'unsafe-inline' 'wasm-unsafe-eval'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; media-src 'self' data: blob:; connect-src 'self'"
        ]
        guard let response = HTTPURLResponse(
            url: url,
            statusCode: 200,
            httpVersion: "HTTP/1.1",
            headerFields: headers
        ) else {
            urlSchemeTask.didFailWithError(URLError(.cannotParseResponse))
            return
        }
        urlSchemeTask.didReceive(response)
        urlSchemeTask.didReceive(data)
        urlSchemeTask.didFinish()
    }

    func webView(_ webView: WKWebView, stop urlSchemeTask: any WKURLSchemeTask) {}

    private static func mimeType(for ext: String) -> String {
        switch ext.lowercased() {
        case "html": return "text/html; charset=utf-8"
        case "js": return "text/javascript; charset=utf-8"
        case "wasm": return "application/wasm"
        case "swf": return "application/x-shockwave-flash"
        case "png": return "image/png"
        case "json": return "application/json; charset=utf-8"
        default: return "application/octet-stream"
        }
    }
}

private final class InteractiveGameWebView: WKWebView {
    override var acceptsFirstResponder: Bool { true }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.intersection(.deviceIndependentFlagsMask).contains(.command) {
            return super.performKeyEquivalent(with: event)
        }
        return false
    }
}

@MainActor
final class OriginalGameView: NSView, WKNavigationDelegate, WKScriptMessageHandler {
    private static let audioHandlerName = "deAudio"
    private static let bridgeHandlerName = "deBridgeState"
    private static let diagnosticDisplayScript = """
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
        window.deDisplayTick = () => {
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

    let webView: WKWebView
    private let audioBridge: OriginalAudioBridge
    private let launchConfig: LaunchConfiguration
    private let isDiagnostic: Bool
    private var muted: Bool
    private var padTimer: Timer?
    private var diagnosticTimer: Timer?
    private var tickInFlight = false
    private var appDeactivateObserver: NSObjectProtocol?
    private var appActivateObserver: NSObjectProtocol?
    private var lastP1Mask = 0
    private var lastP2Mask = 0

    var onTelemetryUpdate: ((BridgeTelemetry) -> Void)?

    init(configuration: LaunchConfiguration) {
        let procArgs = ProcessInfo.processInfo.arguments
        let diag = procArgs.contains("--self-test")
            || procArgs.contains("--player-snapshot")
            || procArgs.contains("--render-ui-previews")
        self.isDiagnostic = diag
        self.launchConfig = configuration
        self.muted = configuration.startMuted || configuration.silentAudio || diag
        self.audioBridge = OriginalAudioBridge(silent: configuration.silentAudio || diag)

        let wkConfig = WKWebViewConfiguration()
        wkConfig.websiteDataStore = .nonPersistent()
        wkConfig.mediaTypesRequiringUserActionForPlayback = []
        wkConfig.preferences.setValue(false, forKey: "developerExtrasEnabled")
        if diag {
            wkConfig.preferences.inactiveSchedulingPolicy = .none
        }

        let contentController = WKUserContentController()
        var preludeLines: [String] = []
        if configuration.silentAudio || diag {
            preludeLines.append("window.deSilent = true;")
        }
        if configuration.startMuted || configuration.silentAudio || diag {
            preludeLines.append("window.deStartMuted = true;")
        }
        if !preludeLines.isEmpty {
            contentController.addUserScript(
                WKUserScript(
                    source: preludeLines.joined(separator: "\n"),
                    injectionTime: .atDocumentStart,
                    forMainFrameOnly: true
                )
            )
        }
        if diag {
            contentController.addUserScript(
                WKUserScript(
                    source: Self.diagnosticDisplayScript,
                    injectionTime: .atDocumentStart,
                    forMainFrameOnly: true
                )
            )
        }

        if let playerRoot = OriginalResources.locatePlayerRoot() {
            wkConfig.setURLSchemeHandler(
                DoubleEdgedBundleSchemeHandler(root: playerRoot),
                forURLScheme: DoubleEdgedBundleSchemeHandler.scheme
            )
            if let bridgeJS = try? String(contentsOf: playerRoot.appendingPathComponent("audio-bridge.js"), encoding: .utf8) {
                contentController.addUserScript(
                    WKUserScript(source: bridgeJS, injectionTime: .atDocumentStart, forMainFrameOnly: true)
                )
            }
        }

        contentController.addScriptMessageHandler(audioBridge, contentWorld: .page, name: Self.audioHandlerName)
        wkConfig.userContentController = contentController

        self.webView = InteractiveGameWebView(frame: .zero, configuration: wkConfig)
        super.init(frame: .zero)

        contentController.add(self, name: Self.bridgeHandlerName)

        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor

        webView.navigationDelegate = self
        webView.translatesAutoresizingMaskIntoConstraints = false
        webView.setValue(false, forKey: "drawsBackground")
        addSubview(webView)
        NSLayoutConstraint.activate([
            webView.leadingAnchor.constraint(equalTo: leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: trailingAnchor),
            webView.topAnchor.constraint(equalTo: topAnchor),
            webView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])

        audioBridge.setMuted(muted)
        loadOriginalGame()
        startControllerPolling()
        if isDiagnostic {
            startDiagnosticDisplayLoop()
        } else {
            installAppFocusObservers()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func shutdown() {
        padTimer?.invalidate()
        padTimer = nil
        diagnosticTimer?.invalidate()
        diagnosticTimer = nil
        if let obs = appDeactivateObserver { NotificationCenter.default.removeObserver(obs) }
        if let obs = appActivateObserver { NotificationCenter.default.removeObserver(obs) }
        appDeactivateObserver = nil
        appActivateObserver = nil
        webView.configuration.userContentController.removeScriptMessageHandler(forName: Self.audioHandlerName, contentWorld: .page)
        webView.configuration.userContentController.removeScriptMessageHandler(forName: Self.bridgeHandlerName)
        audioBridge.stop()
    }

    func focusCanvas() {
        window?.makeFirstResponder(webView)
        webView.evaluateJavaScript("window.deInput && window.deInput.setFocus(true)", completionHandler: nil)
    }

    func setCheats(_ state: TrainerState) {
        let js = """
        window.deHost && window.deHost.setCheats({
            infHealth: \(state.infHealth ? "true" : "false"),
            infWeapon: \(state.infWeapon ? "true" : "false"),
            oneHitKill: \(state.oneHitKill ? "true" : "false")
        })
        """
        evaluateAndDecodeTelemetry(js)
        if state.unlockAllLevels {
            unlockAllLevels()
        }
        focusCanvas()
    }

    func unlockAllLevels() {
        evaluateAndDecodeTelemetry("window.deHost && window.deHost.unlockAllLevels()")
        focusCanvas()
    }

    func openWorldMap() {
        evaluateAndDecodeTelemetry("window.deHost && window.deHost.gotoLevelSelect()")
        focusCanvas()
    }

    func jumpToStage(stage: Int, players: Int) {
        let clamped = max(1, min(12, stage))
        let pCount = players == 2 ? 2 : 1
        evaluateAndDecodeTelemetry("window.deHost && window.deHost.jumpToLevel(\(clamped), \(pCount))")
        focusCanvas()
    }

    func togglePause() {
        evaluateAndDecodeTelemetry("window.deHost && window.deHost.togglePause()")
        focusCanvas()
    }

    func skipToTitle() {
        evaluateAndDecodeTelemetry("window.deHost && window.deHost.skipToTitle()")
        focusCanvas()
    }

    func warpToBoss() {
        evaluateAndDecodeTelemetry("window.deHost && window.deHost.warpToBoss()")
        focusCanvas()
    }

    @discardableResult
    func toggleMute() -> Bool {
        setMuted(!muted)
        return muted
    }

    func setMuted(_ value: Bool) {
        muted = value || launchConfig.silentAudio
        audioBridge.setMuted(muted)
        webView.evaluateJavaScript("window.deHost && window.deHost.setMuted(\(muted ? "true" : "false"))", completionHandler: nil)
        focusCanvas()
    }

    var isMuted: Bool { muted }

    func restartGame() {
        loadOriginalGame()
    }

    func queryBridgeState() async -> BridgeTelemetry? {
        await withCheckedContinuation { continuation in
            webView.evaluateJavaScript("JSON.stringify(window.deHost && window.deHost.getState())") { value, _ in
                guard let json = value as? String,
                      let data = json.data(using: .utf8),
                      let decoded = try? JSONDecoder().decode(BridgeTelemetry.self, from: data) else {
                    continuation.resume(returning: nil)
                    return
                }
                continuation.resume(returning: decoded)
            }
        }
    }

    func captureCanvasPNGData() async -> Data? {
        let expr = """
        (() => {
            const c = window.deHost?.player?.shadowRoot?.querySelector('canvas');
            if (!c || !c.width || !c.height) return null;
            const off = document.createElement('canvas');
            off.width = 1100;
            off.height = 800;
            const ctx = off.getContext('2d');
            ctx.imageSmoothingEnabled = false;
            ctx.drawImage(c, 0, 0, 1100, 800);
            return off.toDataURL('image/png');
        })()
        """
        return await withCheckedContinuation { continuation in
            webView.evaluateJavaScript(expr) { value, _ in
                let prefix = "data:image/png;base64,"
                guard let str = value as? String, str.hasPrefix(prefix),
                      let data = Data(base64Encoded: String(str.dropFirst(prefix.count))) else {
                    continuation.resume(returning: nil)
                    return
                }
                continuation.resume(returning: data)
            }
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        focusCanvas()
        setMuted(muted)
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void
    ) {
        let allowed = navigationAction.request.url?.scheme == DoubleEdgedBundleSchemeHandler.scheme
        decisionHandler(allowed ? .allow : .cancel)
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == Self.bridgeHandlerName,
              let dict = message.body as? [String: Any],
              let data = try? JSONSerialization.data(withJSONObject: dict),
              let decoded = try? JSONDecoder().decode(BridgeTelemetry.self, from: data) else {
            return
        }
        onTelemetryUpdate?(decoded)
    }

    private func loadOriginalGame() {
        guard OriginalResources.locatePlayerRoot() != nil else {
            webView.loadHTMLString(
                "<html><body style='background:#000;color:#f5e6c8;font:15px -apple-system;display:grid;place-items:center;height:100vh;margin:0'>未找到 OriginalPlayer 原版游戏资源</body></html>",
                baseURL: nil
            )
            return
        }
        var comps = URLComponents(url: DoubleEdgedBundleSchemeHandler.entryURL, resolvingAgainstBaseURL: false)!
        var items: [URLQueryItem] = []
        if launchConfig.trainer.infHealth { items.append(URLQueryItem(name: "infHealth", value: "1")) }
        if launchConfig.trainer.infWeapon { items.append(URLQueryItem(name: "infWeapon", value: "1")) }
        if launchConfig.trainer.oneHitKill { items.append(URLQueryItem(name: "oneHitKill", value: "1")) }
        if launchConfig.trainer.unlockAllLevels { items.append(URLQueryItem(name: "unlockAll", value: "1")) }
        if let stage = launchConfig.initialStage {
            items.append(URLQueryItem(name: "level", value: String(stage)))
            items.append(URLQueryItem(name: "players", value: String(launchConfig.players)))
        }
        if !items.isEmpty {
            comps.queryItems = items
        }
        webView.load(URLRequest(url: comps.url ?? DoubleEdgedBundleSchemeHandler.entryURL))
    }

    private func evaluateAndDecodeTelemetry(_ js: String) {
        webView.evaluateJavaScript("JSON.stringify(\(js))") { [weak self] value, _ in
            guard let self,
                  let str = value as? String,
                  let data = str.data(using: .utf8),
                  let decoded = try? JSONDecoder().decode(BridgeTelemetry.self, from: data) else {
                return
            }
            Task { @MainActor in
                self.onTelemetryUpdate?(decoded)
            }
        }
    }

    private func startDiagnosticDisplayLoop() {
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, !self.webView.isLoading, !self.tickInFlight else { return }
                self.tickInFlight = true
                _ = try? await self.webView.evaluateJavaScript("void window.deDisplayTick?.()")
                self.tickInFlight = false
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        diagnosticTimer = timer
    }

    private func installAppFocusObservers() {
        // IMPORTANT: Only release held keys when the entire app deactivates (⌘Tab to another app).
        // Opening or scrolling the non-activating Move Guide NSPanel NEVER triggers setFocus(false)!
        appDeactivateObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                _ = try? await self?.webView.evaluateJavaScript("window.deInput && window.deInput.setFocus(false)")
            }
        }
        appActivateObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.focusCanvas()
            }
        }
    }

    private func startControllerPolling() {
        padTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.pollControllers()
            }
        }
    }

    private func pollControllers() {
        let pads = GCController.controllers()
        let p1 = pads.count >= 1 ? Self.readGamepadMask(pads[0], includeConfirmBit: true) : 0
        let p2 = pads.count >= 2 ? Self.readGamepadMask(pads[1], includeConfirmBit: false) : 0
        guard p1 != lastP1Mask || p2 != lastP2Mask else { return }
        lastP1Mask = p1
        lastP2Mask = p2
        webView.evaluateJavaScript("window.deInput && window.deInput.setControllers(\(p1), \(p2))", completionHandler: nil)
    }

    private static func readGamepadMask(_ controller: GCController, includeConfirmBit: Bool) -> Int {
        var mask = 0
        if let gp = controller.extendedGamepad {
            let dead: Float = 0.34
            if gp.dpad.left.isPressed || gp.leftThumbstick.xAxis.value < -dead { mask |= 1 << 0 }
            if gp.dpad.right.isPressed || gp.leftThumbstick.xAxis.value > dead { mask |= 1 << 1 }
            if gp.dpad.up.isPressed || gp.leftThumbstick.yAxis.value > dead { mask |= 1 << 2 }
            if gp.dpad.down.isPressed || gp.leftThumbstick.yAxis.value < -dead { mask |= 1 << 3 }

            // Attack: X or B; Jump: A; Special (Attack + Jump simultaneously): Y or R1/L1
            let special = gp.buttonY.isPressed || gp.rightShoulder.isPressed || gp.leftShoulder.isPressed
            if gp.buttonX.isPressed || gp.buttonB.isPressed || special { mask |= 1 << 4 }
            if gp.buttonA.isPressed || special { mask |= 1 << 5 }
            if includeConfirmBit && (gp.buttonOptions?.isPressed == true) { mask |= 1 << 6 }
            if gp.buttonMenu.isPressed { mask |= 1 << 7 }
        } else if let micro = controller.microGamepad {
            if micro.dpad.left.isPressed { mask |= 1 << 0 }
            if micro.dpad.right.isPressed { mask |= 1 << 1 }
            if micro.dpad.up.isPressed { mask |= 1 << 2 }
            if micro.dpad.down.isPressed { mask |= 1 << 3 }
            if micro.buttonX.isPressed { mask |= 1 << 4 }
            if micro.buttonA.isPressed { mask |= 1 << 5 }
            if micro.buttonMenu.isPressed { mask |= 1 << 7 }
        }
        return mask
    }
}
