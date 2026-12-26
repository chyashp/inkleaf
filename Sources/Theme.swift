import AppKit

enum Theme: String, CaseIterable {
    case system, light, dark

    var title: String { rawValue.capitalized }

    static var current: Theme {
        get { Theme(rawValue: UserDefaults.standard.string(forKey: "theme") ?? "") ?? .system }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: "theme")
            apply()
        }
    }

    /// Setting the app appearance covers title bars, toolbars, menus, dialogs,
    /// scrollbars and the web view's prefers-color-scheme.
    static func apply() {
        switch current {
        case .system: NSApp.appearance = nil
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }
}

enum ReaderFont: String, CaseIterable {
    case serif, sans, book, mono

    var title: String {
        switch self {
        case .serif: return "Serif (New York)"
        case .sans: return "Sans (San Francisco)"
        case .book: return "Book (Charter)"
        case .mono: return "Mono (SF Mono)"
        }
    }

    static var current: ReaderFont {
        get { ReaderFont(rawValue: UserDefaults.standard.string(forKey: "font") ?? "") ?? .serif }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "font") }
    }
}

enum Zoom {
    static var current: CGFloat {
        get {
            let v = UserDefaults.standard.double(forKey: "zoom")
            return v == 0 ? 1 : CGFloat(v)
        }
        set { UserDefaults.standard.set(Double(min(3, max(0.5, newValue))), forKey: "zoom") }
    }
}

private func hex(_ v: Int) -> NSColor {
    NSColor(srgbRed: CGFloat(v >> 16 & 0xff) / 255, green: CGFloat(v >> 8 & 0xff) / 255,
            blue: CGFloat(v & 0xff) / 255, alpha: 1)
}

private func dynamic(_ light: Int, _ dark: Int) -> NSColor {
    NSColor(name: nil) { appearance in
        hex(appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light)
    }
}

// Keep in step with --bg and --text in style.css.
extension NSColor {
    static let pageBackground = dynamic(0xffffff, 0x121316)
    static let pageText = dynamic(0x16181d, 0xeceef2)
}
