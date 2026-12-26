import AppKit

final class RecentMenu: NSObject, NSMenuDelegate {
    static let shared = RecentMenu()

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        for url in NSDocumentController.shared.recentDocumentURLs {
            let item = menu.addItem(withTitle: url.lastPathComponent, action: #selector(open), keyEquivalent: "")
            item.target = self
            item.representedObject = url
            item.toolTip = url.path
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Clear Menu",
                     action: #selector(NSDocumentController.clearRecentDocuments(_:)), keyEquivalent: "")
    }

    @objc private func open(_ sender: NSMenuItem) {
        if let url = sender.representedObject as? URL { openDocuments([url]) }
    }
}

enum MainMenu {
    static func themeMenu() -> NSMenu {
        let menu = NSMenu(title: "Theme")
        for theme in Theme.allCases {
            let item = menu.addItem(withTitle: theme.title,
                                    action: #selector(AppDelegate.chooseTheme), keyEquivalent: "")
            item.representedObject = theme.rawValue
        }
        return menu
    }

    static func fontMenu() -> NSMenu {
        let menu = NSMenu(title: "Reader Font")
        for font in ReaderFont.allCases {
            let item = menu.addItem(withTitle: font.title,
                                    action: #selector(DocumentWindowController.chooseFont), keyEquivalent: "")
            item.representedObject = font.rawValue
        }
        return menu
    }

    static func build() -> NSMenu {
        let main = NSMenu()

        func menu(_ title: String) -> NSMenu {
            let item = main.addItem(withTitle: title, action: nil, keyEquivalent: "")
            let sub = NSMenu(title: title)
            item.submenu = sub
            return sub
        }
        @discardableResult
        func add(_ menu: NSMenu, _ title: String, _ action: Selector?, _ key: String = "",
                 _ modifiers: NSEvent.ModifierFlags = .command) -> NSMenuItem {
            let item = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
            item.keyEquivalentModifierMask = modifiers
            return item
        }

        let app = menu("Inkleaf")
        add(app, "About Inkleaf", #selector(NSApplication.orderFrontStandardAboutPanel(_:)))
        app.addItem(.separator())
        add(app, "Hide Inkleaf", #selector(NSApplication.hide(_:)), "h")
        add(app, "Hide Others", #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option])
        add(app, "Show All", #selector(NSApplication.unhideAllApplications(_:)))
        app.addItem(.separator())
        add(app, "Quit Inkleaf", #selector(NSApplication.terminate(_:)), "q")

        let file = menu("File")
        add(file, "Open…", #selector(NSDocumentController.openDocument(_:)), "o")
        let recent = NSMenu(title: "Open Recent")
        recent.delegate = RecentMenu.shared
        add(file, "Open Recent", nil).submenu = recent
        file.addItem(.separator())
        add(file, "Close", #selector(NSWindow.performClose(_:)), "w")
        add(file, "Save", #selector(NSDocument.save(_:)), "s")

        let edit = menu("Edit")
        add(edit, "Undo", Selector(("undo:")), "z")
        add(edit, "Redo", Selector(("redo:")), "z", [.command, .shift])
        edit.addItem(.separator())
        add(edit, "Cut", #selector(NSText.cut(_:)), "x")
        add(edit, "Copy", #selector(NSText.copy(_:)), "c")
        add(edit, "Paste", #selector(NSText.paste(_:)), "v")
        add(edit, "Select All", #selector(NSText.selectAll(_:)), "a")
        edit.addItem(.separator())
        for (title, key, tag, mods) in [
            ("Find…", "f", NSTextFinder.Action.showFindInterface, NSEvent.ModifierFlags.command),
            ("Find Next", "g", .nextMatch, .command),
            ("Find Previous", "g", .previousMatch, [.command, .shift])] {
            add(edit, title, #selector(DocumentWindowController.find(_:)), key, mods).tag = tag.rawValue
        }

        let view = menu("View")
        add(view, "Edit Source", #selector(DocumentWindowController.toggleEditing), "e")
        view.addItem(.separator())
        add(view, "Zoom In", #selector(DocumentWindowController.zoomIn), "+")
        let plain = add(view, "Zoom In", #selector(DocumentWindowController.zoomIn), "=")
        plain.isHidden = true
        plain.allowsKeyEquivalentWhenHidden = true
        add(view, "Zoom Out", #selector(DocumentWindowController.zoomOut), "-")
        add(view, "Actual Size", #selector(DocumentWindowController.actualSize), "0")
        view.addItem(.separator())
        add(view, "Theme", nil).submenu = themeMenu()
        add(view, "Reader Font", nil).submenu = fontMenu()
        view.addItem(.separator())
        add(view, "Enter Full Screen", #selector(NSWindow.toggleFullScreen(_:)), "f", [.command, .control])

        let window = menu("Window")
        add(window, "Minimize", #selector(NSWindow.performMiniaturize(_:)), "m")
        add(window, "Zoom", #selector(NSWindow.performZoom(_:)))
        NSApp.windowsMenu = window

        return main
    }
}
