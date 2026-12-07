import AppKit
import WebKit
import GameController

@MainActor final class Player: WKWebView, WKNavigationDelegate {
    let route:URL
    let diagnostic:Bool
    var pads:[GCController?]=[nil,nil]
    var lastMask=0
    var sampling:Timer?
    var evaluating=false
    init(_ edition:Int, diagnostic:Bool){
        self.diagnostic=diagnostic
        let path=edition<5 ? "stage.html?edition=\(edition)" : "editions/\(edition)/index.html?edition=\(edition)"
        route=URL(string:"temple-local://game/"+path+(diagnostic ? "&test":""))!
        let cfg=WKWebViewConfiguration()
        cfg.setURLSchemeHandler(BundledMovieFiles(root:archive),forURLScheme:"temple-local")
        cfg.preferences.javaScriptCanOpenWindowsAutomatically=false
        cfg.preferences.inactiveSchedulingPolicy = .none
        cfg.mediaTypesRequiringUserActionForPlayback = []
        if diagnostic {
            cfg.websiteDataStore = .nonPersistent()
            let source="""
            window.templeSilent=true;
            window.addEventListener('error',e=>(window.templeErrors??=[]).push(e.message));
            window.addEventListener('unhandledrejection',e=>(window.templeErrors??=[]).push(String(e.reason)));
            for(const name of ['AudioContext','webkitAudioContext']){
                const C=window[name];if(!C)continue;
                window[name]=class extends C{get destination(){if(!this._quiet){const g=this.createGain();g.gain.value=0;g.connect(super.destination);this._quiet=g}return this._quiet}};
            }
            document.addEventListener('play',e=>{if(e.target instanceof HTMLMediaElement)e.target.muted=true},true);
            """ + Self.diagnosticDisplay + ((try? String(contentsOf:archive.appendingPathComponent("native-test.js"),encoding:.utf8)) ?? "")
            cfg.userContentController.addUserScript(WKUserScript(source:source,injectionTime:.atDocumentStart,forMainFrameOnly:true))
        }
        super.init(frame:NSRect(x:0,y:0,width:800,height:600),configuration:cfg)
        navigationDelegate=self;autoresizingMask=[.width,.height]
        load(URLRequest(url:route))
        sampling=Timer(timeInterval:1.0/60,target:self,selector:#selector(tick),userInfo:nil,repeats:true)
        RunLoop.main.add(sampling!,forMode:.common)
    }
    required init?(coder:NSCoder){fatalError()}
    func closePlayer(){sampling?.invalidate();sampling=nil;stopLoading();evaluateJavaScript("window.temple?.release();window.temple?.player?.ruffle().suspend();if(window.templeGame)templeGame.paused=true");removeFromSuperview()}
    @objc func tick(){
        if diagnostic {
            guard !evaluating && !isLoading else{return};evaluating=true
            evaluateJavaScript("void window.templeDisplayTick?.()"){[weak self] _,_ in self?.evaluating=false};return
        }
        let connected=GCController.controllers().filter{$0.extendedGamepad != nil}
        for i in pads.indices where !connected.contains(where:{$0===pads[i]}) {pads[i]=nil}
        for c in connected where !pads.contains(where:{$0===c}) {
            if let index=pads.firstIndex(where:{$0==nil}){pads[index]=c;c.playerIndex=index==0 ? .index1:.index2}
        }
        var mask=0
        if window?.isKeyWindow==true{
            for i in pads.indices{
                guard let p=pads[i]?.extendedGamepad else{continue}
                let x=p.leftThumbstick.xAxis.value
                let keys=[p.dpad.left.isPressed || x < -0.4,p.dpad.right.isPressed || x > 0.4,p.dpad.up.isPressed || p.buttonA.isPressed || p.leftThumbstick.yAxis.value>0.5]
                for j in keys.indices where keys[j]{mask |= 1 << (3*i+j)}
            }
        }
        if mask != lastMask {lastMask=mask;evaluateJavaScript("window.temple?.pads(\(mask))")}
    }
    func webView(_ webView:WKWebView,decidePolicyFor action:WKNavigationAction)async->WKNavigationActionPolicy{
        action.targetFrame?.isMainFrame==true && action.request.url==route ? .allow : .cancel
    }
    func webViewWebContentProcessDidTerminate(_ webView:WKWebView){if !diagnostic {reload()}}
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
            window.templeDisplayTick = () => {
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
              url.scheme == "temple-local", url.host == "game", url.port == nil, url.user == nil, url.password == nil,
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
                    "default-src 'none'", "script-src temple-local: blob: 'unsafe-inline' 'wasm-unsafe-eval' 'unsafe-eval'",
                    "connect-src temple-local: blob: data:", "worker-src temple-local: blob:",
                    "style-src temple-local: 'unsafe-inline'", "img-src temple-local: blob: data:",
                    "font-src temple-local: data:", "media-src temple-local: blob: data:", "base-uri 'none'",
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
        "xml": "application/xml", "fnt": "text/xml", "ttf": "font/ttf", "mp3": "audio/mpeg", "ogg": "audio/ogg"
    ]
}
