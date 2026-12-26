import AppKit

@objc(MarkdownDocument)
final class MarkdownDocument: NSDocument {
    /// Always uses "\n" line endings; the original style is restored on save.
    var text = ""
    private var encoding = String.Encoding.utf8
    private var usesCRLF = false
    private var hasBOM = false

    private var watcher: Timer?
    private var seenStamp: String?

    override class var autosavesInPlace: Bool { false }

    var editor: DocumentWindowController? { windowControllers.first as? DocumentWindowController }

    override func makeWindowControllers() {
        addWindowController(DocumentWindowController())
        startWatching()
    }

    private static func decode(_ data: Data) -> (String, String.Encoding, bom: Bool)? {
        if data.starts(with: [0xEF, 0xBB, 0xBF]) {
            return String(data: data.dropFirst(3), encoding: .utf8).map { ($0, .utf8, true) }
        }
        if data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF]) {
            return String(data: data, encoding: .utf16).map { ($0, .utf16, false) }
        }
        if let s = String(data: data, encoding: .utf8) { return (s, .utf8, false) }
        // Binary files are refused rather than shown as garbage.
        if data.contains(0) { return nil }
        return String(data: data, encoding: .windowsCP1252).map { ($0, .windowsCP1252, false) }
    }

    override func read(from data: Data, ofType typeName: String) throws {
        guard let (string, enc, bom) = Self.decode(data) else {
            throw CocoaError(.fileReadUnknownStringEncoding)
        }
        encoding = enc
        hasBOM = bom
        usesCRLF = string.contains("\r\n")
        text = string.replacingOccurrences(of: "\r\n", with: "\n")
    }

    override func data(ofType typeName: String) throws -> Data {
        let out = usesCRLF ? text.replacingOccurrences(of: "\n", with: "\r\n") : text
        // Characters that do not fit the original encoding upgrade the file to UTF-8.
        guard var data = out.data(using: encoding) ?? out.data(using: .utf8) else {
            throw CocoaError(.fileWriteInapplicableStringEncoding)
        }
        if hasBOM { data = Data([0xEF, 0xBB, 0xBF]) + data }
        return data
    }

    // Cmd+S on an unchanged document must not touch the file.
    override func save(_ sender: Any?) {
        if isDocumentEdited { super.save(sender) }
    }

    // MARK: Reload when the file changes on disk

    private var diskStamp: String? {
        guard let path = fileURL?.path,
              let a = try? FileManager.default.attributesOfItem(atPath: path) else { return nil }
        let date = (a[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
        return "\(date)-\(a[.size] ?? 0)-\(a[.systemFileNumber] ?? 0)"
    }

    // Polling survives the delete-and-rename saves most editors do.
    private func startWatching() {
        seenStamp = diskStamp
        watcher = Timer.scheduledTimer(withTimeInterval: 0.7, repeats: true) { [weak self] _ in
            self?.checkDisk()
        }
    }

    private func checkDisk() {
        guard let url = fileURL, let stamp = diskStamp, stamp != seenStamp else { return }
        // Wait for an open sheet (save, close warning) to finish.
        if windowForSheet?.attachedSheet != nil { return }
        seenStamp = stamp
        guard let data = try? Data(contentsOf: url), let (string, _, _) = Self.decode(data) else { return }
        if string.replacingOccurrences(of: "\r\n", with: "\n") == text { return markInSync(url) }
        if !isDocumentEdited { return reload(data, from: url) }

        guard let window = windowForSheet else { return }
        let alert = NSAlert()
        alert.messageText = "“\(url.lastPathComponent)” changed on disk"
        alert.informativeText = "You have unsaved edits. Reloading discards them."
        alert.addButton(withTitle: "Keep My Edits")
        alert.addButton(withTitle: "Reload from Disk").hasDestructiveAction = true
        alert.beginSheetModal(for: window) { [weak self] response in
            if response == .alertSecondButtonReturn { self?.reload(data, from: url) }
        }
    }

    private func markInSync(_ url: URL) {
        fileModificationDate = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
    }

    private func reload(_ data: Data, from url: URL) {
        guard (try? read(from: data, ofType: fileType ?? "")) != nil else { return }
        undoManager?.removeAllActions()
        updateChangeCount(.changeCleared)
        markInSync(url)
        editor?.textDidReload()
    }

    override func save(to url: URL, ofType typeName: String, for operation: NSDocument.SaveOperationType,
                       completionHandler: @escaping (Error?) -> Void) {
        super.save(to: url, ofType: typeName, for: operation) { [weak self] error in
            if error == nil { self?.seenStamp = self?.diskStamp }
            completionHandler(error)
        }
    }

    override func close() {
        watcher?.invalidate()
        watcher = nil
        super.close()
    }
}
