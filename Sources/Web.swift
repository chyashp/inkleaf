import AppKit
import WebKit

let markdownExtensions: Set<String> = ["md", "markdown", "mdown", "mkd"]

func openDocuments(_ urls: [URL]) {
    for url in urls {
        NSDocumentController.shared.openDocument(withContentsOf: url, display: true) { _, _, error in
            if let error { NSApp.presentError(error) }
        }
    }
}

func markdownURLs(from info: NSDraggingInfo) -> [URL] {
    let urls = info.draggingPasteboard.readObjects(forClasses: [NSURL.self],
                                                   options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
    return urls.filter { markdownExtensions.contains($0.pathExtension.lowercased()) }
}

/// Resolves a path written in a document against the document's folder.
func resolve(_ url: URL, against document: URL?) -> URL? {
    guard let path = URLComponents(url: url, resolvingAgainstBaseURL: false)?
        .queryItems?.first(where: { $0.name == "p" })?.value, !path.isEmpty else { return nil }
    if path.hasPrefix("/") { return URL(fileURLWithPath: path).standardizedFileURL }
    if path.hasPrefix("~") { return nil }
    guard let folder = document?.deletingLastPathComponent() else { return nil }
    return folder.appendingPathComponent(path).standardizedFileURL
}

/// Serves the bundled page assets and, for images only, files referenced by the document.
final class SchemeHandler: NSObject, WKURLSchemeHandler {
    var documentURL: () -> URL? = { nil }

    private static let images = ["png": "image/png", "jpg": "image/jpeg", "jpeg": "image/jpeg",
                                 "gif": "image/gif", "webp": "image/webp", "svg": "image/svg+xml",
                                 "bmp": "image/bmp", "tif": "image/tiff", "tiff": "image/tiff",
                                 "heic": "image/heic", "avif": "image/avif"]
    private static let assets = ["index.html": "text/html", "style.css": "text/css"]

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url else { return }
        var file: URL?
        var type = ""
        if url.host == "app", let mime = Self.assets[url.lastPathComponent] {
            file = Bundle.main.resourceURL?.appendingPathComponent(url.lastPathComponent)
            type = mime
        } else if url.host == "file", let target = resolve(url, against: documentURL()),
                  let mime = Self.images[target.pathExtension.lowercased()],
                  (try? target.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true {
            file = target
            type = mime
        }
        guard let file, let data = try? Data(contentsOf: file) else {
            task.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        task.didReceive(URLResponse(url: url, mimeType: type, expectedContentLength: data.count,
                                    textEncodingName: type.hasPrefix("text/") ? "utf-8" : nil))
        task.didReceive(data)
        task.didFinish()
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}
}

final class ReaderWebView: WKWebView {
    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        markdownURLs(from: sender).isEmpty ? [] : .copy
    }
    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        markdownURLs(from: sender).isEmpty ? [] : .copy
    }
    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool { true }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let urls = markdownURLs(from: sender)
        openDocuments(urls)
        return !urls.isEmpty
    }
    override func concludeDragOperation(_ sender: NSDraggingInfo?) {}

    // Pinch and Command-scroll change the same saved zoom level as the menu.
    override func magnify(with event: NSEvent) {
        zoom(by: 1 + event.magnification)
    }
    override func scrollWheel(with event: NSEvent) {
        guard event.modifierFlags.contains(.command) else { return super.scrollWheel(with: event) }
        let step: CGFloat = event.hasPreciseScrollingDeltas ? 0.005 : 0.1
        zoom(by: max(0.5, 1 + event.scrollingDeltaY * step))
    }
    private func zoom(by factor: CGFloat) {
        (window?.windowController as? DocumentWindowController)?.zoom(by: factor)
    }
}

final class Reader: NSObject, WKNavigationDelegate {
    static let page = URL(string: "inkleaf://app/index.html")!

    let view: ReaderWebView
    private let handler = SchemeHandler()
    private var loaded = false
    private var source = ""
    private let documentURL: () -> URL?

    init(documentURL: @escaping () -> URL?) {
        self.documentURL = documentURL
        handler.documentURL = documentURL

        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.defaultWebpagePreferences.allowsContentJavaScript = false
        config.setURLSchemeHandler(handler, forURLScheme: "inkleaf")
        for name in ["markdown-it.min.js", "highlight.min.js", "render.js"] {
            guard let url = Bundle.main.resourceURL?.appendingPathComponent(name),
                  let js = try? String(contentsOf: url, encoding: .utf8) else {
                fatalError("Missing bundled resource \(name)")
            }
            config.userContentController.addUserScript(
                WKUserScript(source: js, injectionTime: .atDocumentEnd,
                             forMainFrameOnly: true, in: .defaultClient))
        }
        view = ReaderWebView(frame: .zero, configuration: config)
        super.init()
        view.navigationDelegate = self
        // Without this the web view paints white before the page is ready.
        view.setValue(false, forKey: "drawsBackground")
        view.underPageBackgroundColor = .pageBackground
        view.alphaValue = 0
        view.pageZoom = Zoom.current
        view.load(URLRequest(url: Self.page))
    }

    func show(_ text: String) {
        source = text
        render()
    }

    func render() {
        guard loaded else { return }
        view.callAsyncJavaScript("inkleafRender(source, font)",
                                 arguments: ["source": source, "font": ReaderFont.current.rawValue],
                                 in: nil, in: .defaultClient) { [weak self] result in
            if case .failure(let error) = result { NSLog("Inkleaf render failed: %@", "\(error)") }
            self?.view.alphaValue = 1
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        loaded = true
        render()
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        loaded = false
        view.load(URLRequest(url: Self.page))
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url else { return decisionHandler(.cancel) }
        let isPage = url.scheme == "inkleaf" && url.host == "app" && url.path == Self.page.path
        // Initial load, context-menu reload and in-page anchors.
        if isPage { return decisionHandler(.allow) }
        decisionHandler(.cancel)
        guard action.navigationType == .linkActivated else { return }
        switch url.scheme?.lowercased() {
        case "http", "https", "mailto":
            NSWorkspace.shared.open(url)
        case "inkleaf" where url.host == "file":
            // Only other Markdown files; a document must not be able to launch anything.
            if let target = resolve(url, against: documentURL()),
               markdownExtensions.contains(target.pathExtension.lowercased()) {
                openDocuments([target])
            } else {
                NSSound.beep()
            }
        default:
            NSSound.beep()
        }
    }
}
