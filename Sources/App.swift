import AppKit

/// Empty state: shown when no document is open.
final class WelcomeView: NSView {
    override init(frame: NSRect) {
        super.init(frame: frame)
        registerForDraggedTypes([.fileURL])

        let icon = NSImageView(image: NSApp.applicationIconImage)
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.unregisterDraggedTypes()
        icon.widthAnchor.constraint(equalToConstant: 96).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 96).isActive = true
        let title = NSTextField(labelWithString: "Inkleaf")
        title.font = .systemFont(ofSize: 26, weight: .semibold)
        title.textColor = .pageText
        let hint = NSTextField(labelWithString: "Drop a Markdown file here, or press ⌘O")
        hint.textColor = .secondaryLabelColor
        let button = NSButton(title: "Open…", target: NSDocumentController.shared,
                              action: #selector(NSDocumentController.openDocument(_:)))
        button.keyEquivalent = "\r"

        let stack = NSStackView(views: [icon, title, hint, button])
        stack.orientation = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        stack.centerXAnchor.constraint(equalTo: centerXAnchor).isActive = true
        stack.centerYAnchor.constraint(equalTo: centerYAnchor).isActive = true
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        markdownURLs(from: sender).isEmpty ? [] : .copy
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let urls = markdownURLs(from: sender)
        openDocuments(urls)
        return !urls.isEmpty
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var welcome: NSWindow?

    func applicationWillFinishLaunching(_ notification: Notification) {
        Theme.apply() // before any window exists, so nothing flashes
        NSApp.mainMenu = MainMenu.build()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NotificationCenter.default.addObserver(self, selector: #selector(windowBecameMain),
                                               name: NSWindow.didBecomeMainNotification, object: nil)
        // Give files passed by Finder and restored windows a chance to open first.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { self.showWelcomeIfEmpty() }
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldOpenUntitledFile(_ sender: NSApplication) -> Bool { false }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool { true }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if !hasVisibleWindows && NSDocumentController.shared.documents.isEmpty { showWelcomeIfEmpty() }
        return true
    }

    @objc private func windowBecameMain(_ note: Notification) {
        if (note.object as? NSWindow)?.windowController is DocumentWindowController {
            welcome?.close()
        }
    }

    private func showWelcomeIfEmpty() {
        guard NSDocumentController.shared.documents.isEmpty else { return }
        if welcome == nil {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 520, height: 380),
                                  styleMask: [.titled, .closable, .miniaturizable],
                                  backing: .buffered, defer: false)
            window.title = "Inkleaf"
            window.backgroundColor = .pageBackground
            window.isReleasedWhenClosed = false
            window.isRestorable = false
            window.contentView = WelcomeView(frame: window.contentRect(forFrameRect: window.frame))
            window.center()
            welcome = window
        }
        welcome?.makeKeyAndOrderFront(nil)
    }

    @objc func chooseTheme(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let theme = Theme(rawValue: raw) {
            Theme.current = theme
        }
    }
}

extension AppDelegate: NSMenuItemValidation {
    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        if item.action == #selector(chooseTheme) {
            item.state = item.representedObject as? String == Theme.current.rawValue ? .on : .off
        }
        return true
    }
}

@main
enum Main {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        withExtendedLifetime(delegate) { app.run() }
    }
}
