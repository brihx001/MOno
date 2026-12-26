import SwiftUI

/// About section: links, and information written into the bundle by build.sh.
enum Build {
    static let authorURL = URL(string: "https://github.com/brihx001")!
    static let projectURL = URL(string: "https://github.com/brihx001/MOno")!

    static var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?" }
    static var date: String {
        guard let raw = Bundle.main.infoDictionary?["MOnoBuildDate"] as? String,
              let date = try? Date(raw, strategy: .iso8601) else { return "?" }
        return date.formatted(.dateTime.day().month(.wide).year().hour().minute().locale(Localization.locale))
    }
}

struct SettingsView: View {
    /// Tall enough to show everything without scrolling, if the screen allows.
    static var height: CGFloat { min(980, (NSScreen.main?.visibleFrame.height ?? 800) - 40) }

    @ObservedObject var settings: Settings
    private let families = NSFontManager.shared.availableFontFamilies.filter { !$0.hasPrefix(".") }

    var body: some View {
        Form {
            Section(L("settings.appearance")) {
                Picker(L("settings.font"), selection: $settings.fontName) {
                    ForEach(Settings.systemFonts, id: \.id) { Text(L($0.labelKey)).tag($0.id) }
                    Divider()
                    ForEach(families, id: \.self) { Text($0).tag($0) }
                }
                Picker(L("theme"), selection: $settings.theme) {
                    ForEach(Theme.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                if settings.theme == .custom {
                    ColorPicker(L("settings.background"), selection: color(\.customBackground), supportsOpacity: false)
                    ColorPicker(L("settings.text"), selection: color(\.customText), supportsOpacity: false)
                }
                LabeledContent(L("settings.transparency")) {
                    HStack {
                        Slider(value: $settings.transparency, in: 0...1)
                            .labelsHidden()
                            .accessibilityLabel(L("settings.transparency"))
                        Text(settings.transparency.formatted(.percent.precision(.fractionLength(0))))
                            .monospacedDigit()
                            .frame(width: 44, alignment: .trailing)
                    }
                    .frame(width: 160)
                }
            }
            Section(L("settings.hand")) {
                Picker(L("settings.handStyle"), selection: $settings.handShape) {
                    ForEach(HandShape.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                LabeledContent(L("settings.handColor")) {
                    HStack {
                        if settings.handColor != nil {
                            Button(L("settings.handColorReset")) { settings.handColor = nil }
                        }
                        ColorPicker(L("settings.handColor"), selection: handColor, supportsOpacity: false)
                            .labelsHidden()
                    }
                }
            }
            Section(L("settings.sky")) {
                Toggle(L("settings.sun"), isOn: $settings.showSun)
                Toggle(L("settings.moon"), isOn: $settings.showMoon)
                if settings.showSun || settings.showMoon {
                    TextField(L("settings.coordinates"), text: $settings.coordinates, prompt: Text(placePrompt))
                    if settings.place == nil {
                        Text(L("settings.coordinatesHelp")).font(.caption).foregroundStyle(.red)
                    }
                }
            }
            Section(L("settings.general")) {
                Picker(L("window"), selection: $settings.windowMode) {
                    ForEach(WindowMode.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                Toggle(L("settings.dock"), isOn: $settings.showInDock)
                Picker(L("settings.language"), selection: $settings.language) {
                    ForEach(Language.allCases, id: \.self) { Text($0.label).tag($0) }
                }
            }
            Section(L("about")) {
                LabeledContent(L("about.author")) { Link("brihx", destination: Build.authorURL) }
                LabeledContent(L("about.version"), value: Build.version)
                LabeledContent(L("about.date"), value: Build.date)
                LabeledContent(L("about.source")) { Link("GitHub", destination: Build.projectURL) }
            }
        }
        .formStyle(.grouped)
        // Otherwise the pop-up menus keep their labels in the previous language.
        .id(settings.language)
        .frame(width: 400, height: SettingsView.height)
    }

    /// Place used when the field is empty: "Paris (48.87, 2.33)".
    private var placePrompt: String {
        let zone = TimeZone.autoupdatingCurrent
        guard let p = Place.reference(for: zone) else { return "48.87, 2.33" }
        let city = zone.identifier.split(separator: "/").last.map { $0.replacingOccurrences(of: "_", with: " ") } ?? ""
        return String(format: "%@ (%.2f, %.2f)", city, p.latitude, p.longitude)
    }

    private var handColor: Binding<Color> {
        Binding(get: {
            let dark = NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            return Color(nsColor: settings.dialStyle(systemIsDark: dark).hand)
        }, set: { settings.handColor = NSColor($0) })
    }

    private func color(_ path: ReferenceWritableKeyPath<Settings, NSColor>) -> Binding<Color> {
        Binding(get: { Color(nsColor: settings[keyPath: path]) },
                set: { settings[keyPath: path] = NSColor($0) })
    }
}
