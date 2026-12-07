import WebKit

final class BundledMovieFiles: NSObject, WKURLSchemeHandler {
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
              url.scheme == "brawler-local", url.host == "game", url.port == nil, url.user == nil, url.password == nil,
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
                    "default-src 'none'", "script-src brawler-local: blob: 'unsafe-inline' 'wasm-unsafe-eval' 'unsafe-eval'",
                    "connect-src brawler-local: blob: data:", "worker-src brawler-local: blob:",
                    "style-src brawler-local: 'unsafe-inline'", "img-src brawler-local: blob: data:",
                    "font-src brawler-local: data:", "media-src brawler-local: blob: data:", "base-uri 'none'",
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
