import ServiceManagement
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
    static let size = CGSize(width: 440, height: 760)

    @ObservedObject var settings: Settings
    @State private var tab = 0
    @State private var themeName = ""
    /// Owned by macOS, which can change it at any time: never stored.
    @State private var loginStatus = SMAppService.mainApp.status
    private let families = NSFontManager.shared.availableFontFamilies.filter { !$0.hasPrefix(".") }

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $tab) {
                Form { appearance; themes }.formStyle(.grouped).tabItem { Text(L("settings.appearance")) }.tag(0)
                Form { dial; sky }.formStyle(.grouped).tabItem { Text(L("settings.dial")) }.tag(1)
                Form { general }.formStyle(.grouped).tabItem { Text(L("settings.general")) }.tag(2)
            }
            .padding(.top, 8)
            Form { about }.formStyle(.grouped).scrollDisabled(true).frame(height: 215)
        }
        // Otherwise the pop-up menus keep their labels in the previous language.
        .id(settings.language)
        .frame(width: Self.size.width, height: Self.size.height)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            loginStatus = SMAppService.mainApp.status
        }
    }

    // MARK: Appearance

    private var appearance: some View {
        Section {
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
                .frame(width: 180)
            }
        }
    }

    private var themes: some View {
        Section(L("themes.title")) {
            ForEach(settings.savedThemes) { theme in
                HStack {
                    swatch(theme)
                    Text(theme.name).lineLimit(1)
                    Spacer()
                    Button(L("themes.apply")) { settings.apply(theme) }
                    Menu {
                        Button(L("themes.export")) { ThemeFiles.export(theme) }
                        Button(L("themes.deleteMenu"), role: .destructive) { ThemeFiles.delete(theme, from: settings) }
                    } label: { Image(systemName: "ellipsis.circle") }
                        .menuStyle(.borderlessButton)
                        .menuIndicator(.hidden)
                        .fixedSize()
                        .accessibilityLabel(L("themes.more"))
                }
            }
            HStack {
                TextField(L("themes.name"), text: $themeName, prompt: Text(L("themes.name")))
                    .labelsHidden()
                    .onSubmit(saveTheme)
                Button(L("themes.save"), action: saveTheme).disabled(SavedTheme.clean(themeName).isEmpty)
            }
            Button(L("themes.import")) { ThemeFiles.importThemes(into: settings) }
        }
    }

    private func saveTheme() {
        guard !SavedTheme.clean(themeName).isEmpty else { return }
        settings.saveTheme(named: themeName, systemIsDark: systemIsDark)
        themeName = ""
    }

    private func swatch(_ theme: SavedTheme) -> some View {
        ZStack {
            Circle().fill(swiftUIColor(theme.background))
            Circle().strokeBorder(swiftUIColor(theme.text), lineWidth: 2)
            Circle().fill(swiftUIColor(theme.hand)).frame(width: 8, height: 8)
        }
        .frame(width: 22, height: 22)
        .accessibilityHidden(true)
    }

    // MARK: Dial

    private var dial: some View {
        Section {
            Picker(L("settings.layout"), selection: $settings.dialLayout) {
                ForEach(DialLayout.allCases, id: \.self) { Text($0.label).tag($0) }
            }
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
    }

    private var sky: some View {
        Section(L("settings.sky")) {
            Toggle(L("settings.sun"), isOn: $settings.showSun)
            if settings.showSun {
                Toggle(L("settings.twilight"), isOn: $settings.showTwilight)
                if settings.dialLayout == .twelve { caption(L("settings.twelveHelp")) }
            }
            Toggle(L("settings.moon"), isOn: $settings.showMoon)
            if settings.showSun || settings.showMoon {
                TextField(L("settings.coordinates"), text: $settings.coordinates, prompt: Text(placePrompt))
                if settings.place == nil {
                    Text(L("settings.coordinatesHelp")).font(.caption).foregroundStyle(.red)
                }
            }
        }
    }

    // MARK: General

    private var general: some View {
        Section {
            Picker(L("window"), selection: $settings.windowMode) {
                ForEach(WindowMode.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            Toggle(L("settings.clickThrough"), isOn: $settings.clickThrough)
            if settings.clickThrough { caption(L("settings.clickThroughHelp")) }
            Toggle(L("settings.dock"), isOn: $settings.showInDock)
            Toggle(L("settings.login"), isOn: launchAtLogin)
            if loginStatus == .requiresApproval {
                HStack {
                    caption(L("settings.loginApproval"))
                    Spacer()
                    Button(L("settings.loginOpen")) { SMAppService.openSystemSettingsLoginItems() }
                }
            }
            Picker(L("settings.language"), selection: $settings.language) {
                ForEach(Language.allCases, id: \.self) { Text($0.label).tag($0) }
            }
        }
    }

    private var launchAtLogin: Binding<Bool> {
        Binding(get: { loginStatus == .enabled || loginStatus == .requiresApproval }, set: { on in
            do {
                if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            } catch {
                // Registering an app the user has blocked also throws: the
                // status then explains it better than the error does.
                if SMAppService.mainApp.status != .requiresApproval { NSAlert(error: error).runModal() }
            }
            loginStatus = SMAppService.mainApp.status
        })
    }

    // MARK: About

    private var about: some View {
        Section(L("about")) {
            LabeledContent(L("about.author")) { Link("brihx", destination: Build.authorURL) }
            LabeledContent(L("about.version"), value: Build.version)
            LabeledContent(L("about.date"), value: Build.date)
            LabeledContent(L("about.source")) { Link("GitHub", destination: Build.projectURL) }
        }
    }

    // MARK: Helpers

    private func caption(_ text: String) -> some View {
        Text(text).font(.caption).foregroundStyle(.secondary)
    }

    private var systemIsDark: Bool {
        NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
    }

    /// Place used when the field is empty: "Paris (48.87, 2.33)".
    private var placePrompt: String {
        let zone = TimeZone.autoupdatingCurrent
        guard let p = Place.reference(for: zone) else { return "48.87, 2.33" }
        let city = zone.identifier.split(separator: "/").last.map { $0.replacingOccurrences(of: "_", with: " ") } ?? ""
        return String(format: "%@ (%.2f, %.2f)", city, p.latitude, p.longitude)
    }

    private var handColor: Binding<Color> {
        Binding(get: { Color(nsColor: settings.dialStyle(systemIsDark: systemIsDark).hand) },
                set: { settings.handColor = NSColor($0) })
    }

    private func color(_ path: ReferenceWritableKeyPath<Settings, NSColor>) -> Binding<Color> {
        Binding(get: { Color(nsColor: settings[keyPath: path]) },
                set: { settings[keyPath: path] = NSColor($0) })
    }

    private func swiftUIColor(_ hex: String) -> Color { Color(nsColor: NSColor(hex: hex) ?? .gray) }
}
