import AppKit
import UniformTypeIdentifiers

/// A complete look, stored in the preferences and exchanged as a JSON file.
struct SavedTheme: Codable, Equatable, Identifiable {
    var name: String
    var background: String
    var text: String
    var hand: String
    var handShape: String
    var font: String
    var transparency: Double
    /// Missing without a picture, and in files written before version 0.6.
    var backdrop: String?

    var id: String { name }

    enum ImportError: Error { case invalid }

    /// Files come from other people: anything unusable is refused here, so the
    /// rest of the app can trust the values.
    init(importing data: Data) throws {
        guard data.count < 100_000, var theme = try? JSONDecoder().decode(SavedTheme.self, from: data),
              [theme.background, theme.text, theme.hand].allSatisfy({ NSColor(hex: $0) != nil }),
              theme.transparency.isFinite else { throw ImportError.invalid }
        theme.name = Self.clean(theme.name)
        guard !theme.name.isEmpty else { throw ImportError.invalid }
        theme.transparency = min(max(theme.transparency, 0), 1)
        self = theme
    }

    init(name: String, style: DialStyle, font: String, transparency: Double) {
        self.name = Self.clean(name)
        background = style.background.hex
        text = style.text.hex
        hand = style.hand.hex
        handShape = style.handShape.rawValue
        self.font = font
        backdrop = style.backdrop?.rawValue
        self.transparency = transparency
    }

    static func clean(_ name: String) -> String {
        String(name.components(separatedBy: .controlCharacters).joined()
            .trimmingCharacters(in: .whitespaces).prefix(40))
    }

    func exported() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }
}

extension Settings {
    /// Saves the current look, whatever the theme it comes from.
    func saveTheme(named name: String, systemIsDark: Bool) {
        add(SavedTheme(name: name, style: dialStyle(systemIsDark: systemIsDark), font: fontName, transparency: transparency))
    }

    /// Never replaces an existing theme: "Night" becomes "Night 2".
    func add(_ theme: SavedTheme) {
        var theme = theme
        let base = theme.name
        var n = 2
        while savedThemes.contains(where: { $0.name == theme.name }) {
            theme.name = "\(base) \(n)"
            n += 1
        }
        savedThemes.append(theme)
    }

    func apply(_ saved: SavedTheme) {
        guard let background = NSColor(hex: saved.background), let text = NSColor(hex: saved.text) else { return }
        let picture = saved.backdrop.flatMap(Backdrop.init)
        choose(picture == nil ? .custom : .illustrated, backdrop: picture)
        if picture == nil {
            customBackground = background
            customText = text
        }
        handColor = NSColor(hex: saved.hand)
        handShape = HandShape(rawValue: saved.handShape) ?? .needle
        fontName = saved.font
        transparency = saved.transparency
    }
}

/// File panels and alerts of the saved themes.
enum ThemeFiles {
    static func export(_ theme: SavedTheme) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = theme.name.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try theme.exported().write(to: url, options: .atomic) } catch { NSAlert(error: error).runModal() }
    }

    static func importThemes(into settings: Settings) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = true
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            do {
                settings.add(try SavedTheme(importing: Data(contentsOf: url)))
            } catch SavedTheme.ImportError.invalid {
                let alert = NSAlert()
                alert.messageText = String(format: L("themes.invalid"), url.lastPathComponent)
                alert.runModal()
            } catch {
                NSAlert(error: error).runModal()
            }
        }
    }

    static func delete(_ theme: SavedTheme, from settings: Settings) {
        let alert = NSAlert()
        alert.messageText = String(format: L("themes.confirmDelete"), theme.name)
        alert.addButton(withTitle: L("themes.delete")).hasDestructiveAction = true
        alert.addButton(withTitle: L("themes.cancel"))
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        settings.savedThemes.removeAll { $0.name == theme.name }
    }
}
