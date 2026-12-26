import AppKit
import WebKit

private extension NSToolbarItem.Identifier {
    static let zoomOut = NSToolbarItem.Identifier("zoomOut")
    static let zoomIn = NSToolbarItem.Identifier("zoomIn")
    static let mode = NSToolbarItem.Identifier("mode")
    static let theme = NSToolbarItem.Identifier("theme")
    static let font = NSToolbarItem.Identifier("font")
    static let search = NSToolbarItem.Identifier("search")
}

final class EditorTextView: NSTextView {
    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        markdownURLs(from: sender).isEmpty ? super.draggingEntered(sender) : .copy
    }
    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        markdownURLs(from: sender).isEmpty ? super.draggingUpdated(sender) : .copy
    }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let urls = markdownURLs(from: sender)
        if urls.isEmpty { return super.performDragOperation(sender) }
        openDocuments(urls)
        return true
    }
}

final class DocumentWindowController: NSWindowController, NSToolbarDelegate, NSTextViewDelegate,
                                      NSSearchFieldDelegate, NSMenuItemValidation {
    private var reader: Reader!
    private let editorScroll = NSScrollView()
    private var textView: EditorTextView!
    private var isEditing = false
    private var modeItem: NSToolbarItem?
    private var searchItem: NSSearchToolbarItem?

    private var markdown: MarkdownDocument? { document as? MarkdownDocument }

    convenience init() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 860, height: 900),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable],
                              backing: .buffered, defer: false)
        window.backgroundColor = .pageBackground
        window.minSize = NSSize(width: 480, height: 320)
        window.tabbingIdentifier = "document"
        if let screen = NSScreen.main {
            window.setContentSize(NSSize(width: 860, height: min(900, screen.visibleFrame.height - 80)))
        }
        window.center()
        self.init(window: window)
        shouldCascadeWindows = true
    }

    override var document: AnyObject? {
        didSet { if document != nil && reader == nil { build() } }
    }

    private func build() {
        guard let window, let content = window.contentView else { return }
        reader = Reader(documentURL: { [weak self] in self?.markdown?.fileURL })

        textView = EditorTextView(frame: content.bounds)
        textView.isRichText = false
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.usesFindBar = true
        textView.isIncrementalSearchingEnabled = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isAutomaticLinkDetectionEnabled = false
        textView.smartInsertDeleteEnabled = false
        textView.backgroundColor = .pageBackground
        textView.insertionPointColor = .pageText
        textView.textContainerInset = NSSize(width: 24, height: 20)
        textView.minSize = .zero
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        textView.isVerticallyResizable = true
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true
        textView.delegate = self
        applyEditorStyle()

        editorScroll.documentView = textView
        editorScroll.hasVerticalScroller = true
        editorScroll.backgroundColor = .pageBackground
        editorScroll.isHidden = true

        for view in [reader.view, editorScroll] as [NSView] {
            view.frame = content.bounds
            view.autoresizingMask = [.width, .height]
            content.addSubview(view)
        }

        let toolbar = NSToolbar(identifier: "main")
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        window.toolbar = toolbar
        window.toolbarStyle = .unified

        textDidReload()
        window.makeFirstResponder(reader.view)
    }

    private func applyEditorStyle() {
        let font = NSFont.monospacedSystemFont(ofSize: 14 * Zoom.current, weight: .regular)
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 4
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font, .foregroundColor: NSColor.pageText, .paragraphStyle: paragraph]
        textView.typingAttributes = attributes
        if let storage = textView.textStorage {
            storage.setAttributes(attributes, range: NSRange(location: 0, length: storage.length))
        }
    }

    func textDidReload() {
        guard let markdown else { return }
        let selection = textView.selectedRange()
        textView.string = markdown.text
        applyEditorStyle()
        textView.setSelectedRange(NSRange(location: min(selection.location, (markdown.text as NSString).length), length: 0))
        reader.show(markdown.text)
    }

    func textDidChange(_ notification: Notification) {
        markdown?.text = textView.string
    }

    // The document's undo manager keeps the "edited" state right.
    func undoManager(for view: NSTextView) -> UndoManager? {
        markdown?.undoManager
    }

    // MARK: Actions

    @objc func toggleEditing(_ sender: Any?) {
        isEditing.toggle()
        if !isEditing { reader.show(markdown?.text ?? "") }
        editorScroll.isHidden = !isEditing
        reader.view.isHidden = isEditing
        window?.makeFirstResponder(isEditing ? textView : reader.view)
        updateModeItem()
        searchItem?.isEnabled = !isEditing
    }

    @objc func zoomIn(_ sender: Any?) { setZoom(Zoom.current * 1.1) }
    @objc func zoomOut(_ sender: Any?) { setZoom(Zoom.current / 1.1) }
    @objc func actualSize(_ sender: Any?) { setZoom(1) }
    func zoom(by factor: CGFloat) { setZoom(Zoom.current * factor) }

    private func setZoom(_ value: CGFloat) {
        Zoom.current = value
        for case let controller as DocumentWindowController in
                NSDocumentController.shared.documents.flatMap(\.windowControllers) {
            controller.reader.view.pageZoom = Zoom.current
            controller.applyEditorStyle()
        }
    }

    @objc func chooseFont(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let font = ReaderFont(rawValue: raw) else { return }
        ReaderFont.current = font
        for case let controller as DocumentWindowController in
                NSDocumentController.shared.documents.flatMap(\.windowControllers) {
            controller.reader.render()
        }
    }

    /// The source editor uses the standard find bar; the reader uses the toolbar search field.
    @objc func find(_ sender: NSMenuItem) {
        if isEditing { return textView.performTextFinderAction(sender) }
        switch NSTextFinder.Action(rawValue: sender.tag) {
        case .nextMatch: find(backwards: false)
        case .previousMatch: find(backwards: true)
        default: searchItem?.beginSearchInteraction()
        }
    }

    private func find(backwards: Bool) {
        guard let query = searchItem?.searchField.stringValue, !query.isEmpty else { return }
        let configuration = WKFindConfiguration()
        configuration.backwards = backwards
        configuration.wraps = true
        reader.view.find(query, configuration: configuration) { result in
            if !result.matchFound { NSSound.beep() }
        }
    }

    @objc private func searchSubmitted(_ sender: NSSearchField) {
        find(backwards: NSApp.currentEvent?.modifierFlags.contains(.shift) == true)
    }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        switch item.action {
        case #selector(toggleEditing):
            item.title = isEditing ? "Show Reader" : "Edit Source"
        case #selector(chooseFont):
            item.state = item.representedObject as? String == ReaderFont.current.rawValue ? .on : .off
        default:
            break
        }
        return true
    }

    // MARK: Toolbar

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.flexibleSpace, .zoomOut, .zoomIn, .mode, .font, .theme, .search]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        toolbarDefaultItemIdentifiers(toolbar)
    }

    private func updateModeItem() {
        let label = isEditing ? "Read" : "Edit"
        modeItem?.label = label
        modeItem?.toolTip = isEditing ? "Show reader (⌘E)" : "Edit source (⌘E)"
        modeItem?.image = NSImage(systemSymbolName: isEditing ? "book" : "square.and.pencil",
                                  accessibilityDescription: label)
    }

    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier id: NSToolbarItem.Identifier,
                 willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        switch id {
        case .mode:
            let item = NSToolbarItem(itemIdentifier: id)
            item.isBordered = true
            item.target = self
            item.action = #selector(toggleEditing)
            modeItem = item
            updateModeItem()
            return item
        case .zoomOut, .zoomIn:
            let item = NSToolbarItem(itemIdentifier: id)
            let out = id == .zoomOut
            item.label = out ? "Zoom Out" : "Zoom In"
            item.toolTip = out ? "Zoom out (⌘−)" : "Zoom in (⌘+)"
            item.image = NSImage(systemSymbolName: out ? "minus.magnifyingglass" : "plus.magnifyingglass",
                                 accessibilityDescription: item.label)
            item.isBordered = true
            item.target = self
            item.action = out ? #selector(zoomOut) : #selector(zoomIn)
            return item
        case .font, .theme:
            let item = NSMenuToolbarItem(itemIdentifier: id)
            item.label = id == .font ? "Font" : "Theme"
            item.toolTip = item.label
            item.image = NSImage(systemSymbolName: id == .font ? "textformat" : "circle.lefthalf.filled",
                                 accessibilityDescription: item.label)
            item.menu = id == .font ? MainMenu.fontMenu() : MainMenu.themeMenu()
            item.showsIndicator = false
            return item
        case .search:
            let item = NSSearchToolbarItem(itemIdentifier: id)
            item.searchField.target = self
            item.searchField.action = #selector(searchSubmitted)
            item.searchField.sendsWholeSearchString = true
            item.searchField.sendsSearchStringImmediately = false
            searchItem = item
            return item
        default:
            return nil
        }
    }
}
