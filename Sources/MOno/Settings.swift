import AppKit

enum Theme: String, CaseIterable {
    case auto, light, dark, custom, illustrated
    var label: String {
        switch self {
        case .auto: L("theme.auto")
        case .light: L("theme.light")
        case .dark: L("theme.dark")
        case .custom: L("theme.custom")
        case .illustrated: L("theme.illustrated")
        }
    }
}

enum WindowMode: String, CaseIterable {
    case floating, normal, desktop
    var label: String {
        switch self {
        case .floating: L("window.floating")
        case .normal: L("window.normal")
        case .desktop: L("window.desktop")
        }
    }
}

final class Settings: ObservableObject {
    private let defaults = UserDefaults.standard

    @Published var theme: Theme { didSet { defaults.set(theme.rawValue, forKey: "theme") } }
    /// Picture of the illustrated theme.
    @Published private(set) var backdrop: Backdrop { didSet { defaults.set(backdrop.rawValue, forKey: "backdrop") } }
    @Published var windowMode: WindowMode { didSet { defaults.set(windowMode.rawValue, forKey: "windowMode") } }
    @Published var fontName: String { didSet { defaults.set(fontName, forKey: "fontName") } }
    @Published var customBackground: NSColor { didSet { defaults.set(customBackground.hex, forKey: "customBackground") } }
    @Published var customText: NSColor { didSet { defaults.set(customText.hex, forKey: "customText") } }
    /// 0 = opaque background, 1 = invisible background.
    @Published var transparency: Double { didSet { defaults.set(transparency, forKey: "transparency") } }
    @Published var dialLayout: DialLayout { didSet { defaults.set(dialLayout.rawValue, forKey: "dialLayout") } }
    @Published var handShape: HandShape { didSet { defaults.set(handShape.rawValue, forKey: "handShape") } }
    /// nil: the color defined by the theme.
    @Published var handColor: NSColor? { didSet { defaults.set(handColor?.hex, forKey: "handColor") } }
    @Published var showSun: Bool { didSet { defaults.set(showSun, forKey: "showSun") } }
    @Published var showTwilight: Bool { didSet { defaults.set(showTwilight, forKey: "showTwilight") } }
    @Published var showMoon: Bool { didSet { defaults.set(showMoon, forKey: "showMoon") } }
    /// Coordinates typed by the user; empty: reference city of the time zone.
    @Published var coordinates: String { didSet { defaults.set(coordinates, forKey: "coordinates") } }
    @Published var clickThrough: Bool { didSet { defaults.set(clickThrough, forKey: "clickThrough") } }
    @Published var savedThemes: [SavedTheme] {
        didSet { defaults.set(try? JSONEncoder().encode(savedThemes), forKey: "savedThemes") }
    }
    @Published var showPomodoro: Bool { didSet { defaults.set(showPomodoro, forKey: "showPomodoro") } }
    /// Durations in minutes.
    @Published var pomodoroFocus: Int { didSet { defaults.set(pomodoroFocus, forKey: "pomodoroFocus") } }
    @Published var pomodoroShortBreak: Int { didSet { defaults.set(pomodoroShortBreak, forKey: "pomodoroShortBreak") } }
    @Published var pomodoroLongBreak: Int { didSet { defaults.set(pomodoroLongBreak, forKey: "pomodoroLongBreak") } }
    /// Focus sessions before a long break.
    @Published var pomodoroSessions: Int { didSet { defaults.set(pomodoroSessions, forKey: "pomodoroSessions") } }
    @Published var pomodoroAutoBreak: Bool { didSet { defaults.set(pomodoroAutoBreak, forKey: "pomodoroAutoBreak") } }
    @Published var pomodoroAutoFocus: Bool { didSet { defaults.set(pomodoroAutoFocus, forKey: "pomodoroAutoFocus") } }
    /// Name of a system sound; empty for none.
    @Published var pomodoroSound: String { didSet { defaults.set(pomodoroSound, forKey: "pomodoroSound") } }
    @Published var pomodoroNotify: Bool { didSet { defaults.set(pomodoroNotify, forKey: "pomodoroNotify") } }
    @Published var showInDock: Bool { didSet { defaults.set(showInDock, forKey: "showInDock") } }

    @Published var language: Language { didSet { Localization.select(language) } }

    static let pomodoroMinutes = 1...180
    static let pomodoroSessionRange = 1...12

    init() {
        func integer(_ key: String, _ fallback: Int, in range: ClosedRange<Int>) -> Int {
            min(max(UserDefaults.standard.object(forKey: key) as? Int ?? fallback, range.lowerBound), range.upperBound)
        }
        language = Localization.selected
        theme = Theme(rawValue: defaults.string(forKey: "theme") ?? "") ?? .auto
        backdrop = Backdrop(rawValue: defaults.string(forKey: "backdrop") ?? "") ?? .space
        windowMode = WindowMode(rawValue: defaults.string(forKey: "windowMode") ?? "") ?? .floating
        fontName = defaults.string(forKey: "fontName") ?? Settings.systemFonts[0].id
        customBackground = NSColor(hex: defaults.string(forKey: "customBackground")) ?? NSColor(hex: "1F3A4D")!
        customText = NSColor(hex: defaults.string(forKey: "customText")) ?? NSColor(hex: "F4E9D8")!
        transparency = min(max(defaults.double(forKey: "transparency"), 0), 1)
        dialLayout = DialLayout(rawValue: defaults.string(forKey: "dialLayout") ?? "") ?? .midnightTop
        handShape = HandShape(rawValue: defaults.string(forKey: "handShape") ?? "") ?? .needle
        handColor = NSColor(hex: defaults.string(forKey: "handColor"))
        showSun = defaults.bool(forKey: "showSun")
        showTwilight = defaults.object(forKey: "showTwilight") as? Bool ?? true
        showMoon = defaults.bool(forKey: "showMoon")
        coordinates = defaults.string(forKey: "coordinates") ?? ""
        clickThrough = defaults.bool(forKey: "clickThrough")
        savedThemes = defaults.data(forKey: "savedThemes").flatMap { try? JSONDecoder().decode([SavedTheme].self, from: $0) } ?? []
        showPomodoro = defaults.bool(forKey: "showPomodoro")
        pomodoroFocus = integer("pomodoroFocus", 25, in: Self.pomodoroMinutes)
        pomodoroShortBreak = integer("pomodoroShortBreak", 5, in: Self.pomodoroMinutes)
        pomodoroLongBreak = integer("pomodoroLongBreak", 15, in: Self.pomodoroMinutes)
        pomodoroSessions = integer("pomodoroSessions", 4, in: Self.pomodoroSessionRange)
        pomodoroAutoBreak = defaults.object(forKey: "pomodoroAutoBreak") as? Bool ?? true
        pomodoroAutoFocus = defaults.bool(forKey: "pomodoroAutoFocus")
        pomodoroSound = defaults.string(forKey: "pomodoroSound") ?? "Glass"
        pomodoroNotify = defaults.bool(forKey: "pomodoroNotify")
        showInDock = defaults.object(forKey: "showInDock") as? Bool ?? true
    }

    /// Changes theme. An illustrated one brings its own font, hand and opacity:
    /// those in use before are set aside, and come back with a plain theme.
    func choose(_ new: Theme, backdrop picture: Backdrop? = nil) {
        if new == .illustrated {
            if theme != .illustrated {
                defaults.set(["font": fontName, "hand": handShape.rawValue, "color": handColor?.hex ?? "",
                              "transparency": String(transparency)], forKey: "plainLook")
            }
            backdrop = picture ?? backdrop
            fontName = backdrop.look.font
            handShape = backdrop.look.shape
            handColor = nil
            transparency = 0
        } else if theme == .illustrated, let plain = defaults.dictionary(forKey: "plainLook") as? [String: String] {
            fontName = plain["font"] ?? fontName
            handShape = plain["hand"].flatMap(HandShape.init) ?? handShape
            handColor = NSColor(hex: plain["color"])
            transparency = min(max(plain["transparency"].flatMap(Double.init) ?? 0, 0), 1)
        }
        theme = new
    }

    /// System font variants, missing from the list of families.
    static let systemFonts: [(id: String, labelKey: String, design: NSFontDescriptor.SystemDesign)] = [
        ("@default", "font.default", .default),
        ("@rounded", "font.rounded", .rounded),
        ("@serif", "font.serif", .serif),
        ("@mono", "font.mono", .monospaced),
    ]

    func font(size: CGFloat) -> NSFont {
        let system = NSFont.systemFont(ofSize: size, weight: .medium)
        if let variant = Settings.systemFonts.first(where: { $0.id == fontName }) {
            guard let d = system.fontDescriptor.withDesign(variant.design) else { return system }
            return NSFont(descriptor: d, size: size) ?? system
        }
        // Font uninstalled since the last launch: fall back to the system font.
        return NSFontManager.shared.font(withFamily: fontName, traits: [], weight: 5, size: size) ?? system
    }

    /// nil if the input is unreadable or the time zone has no known city.
    var place: Place? {
        coordinates.allSatisfy(\.isWhitespace) ? .reference(for: .autoupdatingCurrent)
            : Place(coordinates, germanEast: Localization.isGerman)
    }

    func sky(at date: Date) -> SkyDisplay {
        var sky = SkyDisplay()
        let place = place
        if showSun, let place {
            sky.addSun(at: date, place: place, timeZone: .autoupdatingCurrent, layout: dialLayout, twilight: showTwilight)
        }
        if showMoon { sky.moonPhase = Moon.phase(at: date) }
        sky.southern = (place?.latitude ?? 0) < 0
        return sky
    }

    /// Tooltip text: the time, then the displayed sky elements.
    func summary(at date: Date) -> String {
        func time(_ d: Date) -> String { d.formatted(date: .omitted, time: .shortened) }
        var lines = [time(date)]
        let day = showSun ? place.map { Sun(on: date, at: $0, in: .autoupdatingCurrent).day } : nil
        switch day {
        case let .normal(rise, set):
            // + 30 s: formatting truncates, and we want the nearest minute.
            lines.append("\(L("sun.rise")) \(time(rise + 30)), \(L("sun.set")) \(time(set + 30))")
        case .alwaysUp: lines.append(L("sun.alwaysUp"))
        case .alwaysDown: lines.append(L("sun.alwaysDown"))
        case nil: break
        }
        if showMoon {
            let phase = Moon.phase(at: date)
            let lit = Moon.illumination(phase).formatted(.percent.precision(.fractionLength(0)))
            lines.append("\(L("moon.\(Moon.nameIndex(phase))")) (\(lit))")
        }
        return lines.joined(separator: "\n")
    }

    func dialStyle(systemIsDark: Bool) -> DialStyle {
        let light = (NSColor(hex: "FAFAF8")!, NSColor(hex: "1C1C1E")!, NSColor(hex: "E5482D")!)
        let dark = (NSColor(hex: "1C1C1E")!, NSColor(hex: "F2F2F0")!, NSColor(hex: "FF6A4D")!)
        let colors = switch theme {
        case .auto: systemIsDark ? dark : light
        case .light: light
        case .dark: dark
        case .custom: (customBackground, customText, customText)
        case .illustrated: (NSColor(hex: backdrop.look.base)!, NSColor(hex: backdrop.look.text)!, NSColor(hex: backdrop.look.hand)!)
        }
        // Never quite zero: macOS lets clicks through invisible pixels, and
        // the clock could no longer be grabbed.
        let background = colors.0.withAlphaComponent(max(1 - transparency, clickThrough ? 0 : 0.05))
        return DialStyle(background: background, text: colors.1, hand: handColor ?? colors.2,
                         handShape: handShape, backdrop: theme == .illustrated ? backdrop : nil, font: font(size:))
    }
}

extension DialLayout {
    var label: String { L("layout.\(rawValue)") }
}

extension HandShape {
    var label: String { L("hand.\(rawValue)") }
}

extension NSColor {
    convenience init?(hex: String?) {
        guard let hex, hex.count == 6, hex.allSatisfy(\.isHexDigit), let v = UInt32(hex, radix: 16) else { return nil }
        self.init(srgbRed: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255,
                  blue: CGFloat(v & 255) / 255, alpha: 1)
    }

    var hex: String {
        guard let c = usingColorSpace(.sRGB) else { return "000000" }
        func byte(_ x: CGFloat) -> Int { Int((min(max(x, 0), 1) * 255).rounded()) }
        return String(format: "%02X%02X%02X", byte(c.redComponent), byte(c.greenComponent), byte(c.blueComponent))
    }
}
