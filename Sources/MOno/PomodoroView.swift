import AppKit

/// Content of the clock window: the dial, and the Pomodoro block below it.
final class ClockContainer: NSView {
    let clock: ClockView
    let block: PomodoroView

    init(clock: ClockView, block: PomodoroView) {
        self.clock = clock
        self.block = block
        super.init(frame: .zero)
        subviews = [clock, block]
    }

    required init?(coder: NSCoder) { fatalError() }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        let d = bounds.width
        clock.frame = NSRect(x: 0, y: bounds.height - d, width: d, height: d)
        let size = PomodoroView.size(under: d)
        block.frame = NSRect(x: (d - size.width) / 2, y: 0, width: size.width, height: size.height)
        // The height tells whether the window has room for the block.
        block.isHidden = bounds.height <= d
    }
}

/// Start button inside the progress ring, remaining time, skip button.
final class PomodoroView: NSView {
    private final class Button: NSButton {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }

    private let settings: Settings
    private let pomodoro: Pomodoro
    private let toggleButton = Button()
    private let skipButton = Button()
    var makeMenu: (() -> NSMenu)?

    static func size(under diameter: CGFloat) -> NSSize {
        let height = min(max(diameter * 0.2, 28), 64).rounded()
        return NSSize(width: (height * 4.2).rounded(), height: height)
    }

    /// Height added to the window: the block and the gap above it.
    static func extraHeight(under diameter: CGFloat) -> CGFloat {
        size(under: diameter).height + max(6, diameter * 0.04).rounded()
    }

    init(settings: Settings, pomodoro: Pomodoro) {
        self.settings = settings
        self.pomodoro = pomodoro
        super.init(frame: .zero)
        for (button, action) in [(toggleButton, #selector(toggle)), (skipButton, #selector(skip))] {
            button.isBordered = false
            button.imagePosition = .imageOnly
            button.setButtonType(.momentaryChange)
            button.target = self
            button.action = action
            addSubview(button)
        }
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
    }

    required init?(coder: NSCoder) { fatalError() }

    @objc private func toggle() { pomodoro.toggle() }
    @objc private func skip() { pomodoro.skip() }

    private var style: DialStyle {
        settings.dialStyle(systemIsDark: effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua)
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        let h = bounds.height
        toggleButton.frame = NSRect(x: 0, y: 0, width: h, height: h)
        skipButton.frame = NSRect(x: bounds.width - h, y: 0, width: h, height: h)
        refresh()
    }

    func refresh() {
        needsDisplay = true
        let style = style
        func update(_ button: NSButton, _ symbol: String, _ title: String, scale: CGFloat, color: NSColor) {
            button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)?
                .withSymbolConfiguration(.init(pointSize: bounds.height * scale, weight: .semibold))
            button.contentTintColor = color
            if button.toolTip != title { button.toolTip = title }
            button.setAccessibilityLabel(title)
        }
        let running = pomodoro.isRunning
        update(toggleButton, running ? "pause.fill" : "play.fill", L(running ? "pomodoro.pause" : "pomodoro.start"),
               scale: 0.3, color: style.text)
        update(skipButton, "forward.end.fill", L("pomodoro.skip"), scale: 0.26, color: style.text.withAlphaComponent(0.6))

        var summary = pomodoro.title
        if running {
            let end = Date(timeIntervalSinceNow: pomodoro.remaining).formatted(date: .omitted, time: .shortened)
            summary += "\n" + String(format: L("pomodoro.endsAt"), end)
        }
        if toolTip != summary { toolTip = summary }
        setAccessibilityLabel(L("pomodoro"))
        setAccessibilityValue("\(pomodoro.title), \(pomodoro.time)")
    }

    override func draw(_ dirtyRect: NSRect) {
        let style = style, h = bounds.height
        style.background.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: h / 2, yRadius: h / 2).fill()

        // Progress ring around the start button: hand color, or green on breaks.
        let center = NSPoint(x: h / 2, y: h / 2), radius = h * 0.36
        func ring(_ turns: Double, _ color: NSColor) {
            let path = NSBezierPath()
            path.appendArc(withCenter: center, radius: radius, startAngle: 90, endAngle: 90 - turns * 360, clockwise: true)
            path.lineWidth = max(1.5, h * 0.06)
            path.lineCapStyle = .round
            color.setStroke()
            path.stroke()
        }
        let track = NSBezierPath(ovalIn: NSRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
        track.lineWidth = max(1.5, h * 0.06)
        style.text.withAlphaComponent(0.18).setStroke()
        track.stroke()
        if pomodoro.progress > 0 {
            ring(min(pomodoro.progress, 0.9999), pomodoro.phase == .focus ? style.hand : NSColor(hex: "3FA66B")!)
        }

        let room = bounds.width - 2 * h
        func text(_ string: String, size: CGFloat, color: NSColor, baseline: CGFloat) {
            var font = style.font(size).fixedWidthDigits
            func line() -> NSAttributedString { NSAttributedString(string: string, attributes: [.font: font, .foregroundColor: color]) }
            let width = line().size().width
            if width > room { font = style.font(size * room / width).fixedWidthDigits }
            let line = line()
            line.draw(with: NSRect(x: bounds.midX - line.size().width / 2, y: baseline, width: 0, height: 0), options: [])
        }
        text(pomodoro.time, size: h * 0.46, color: style.text, baseline: h * 0.46)
        text(pomodoro.title, size: max(8.5, h * 0.22), color: style.text.withAlphaComponent(0.75), baseline: h * 0.19)
    }

    override func viewDidChangeEffectiveAppearance() { refresh() }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func menu(for event: NSEvent) -> NSMenu? { makeMenu?() }
    override func mouseDown(with event: NSEvent) { window?.performDrag(with: event) }
}

private extension NSFont {
    /// Same font with digits of equal width, so that the time does not wobble.
    var fixedWidthDigits: NSFont {
        let feature: [NSFontDescriptor.FeatureKey: Int] = [.typeIdentifier: kNumberSpacingType, .selectorIdentifier: kMonospacedNumbersSelector]
        return NSFont(descriptor: fontDescriptor.addingAttributes([.featureSettings: [feature]]), size: pointSize) ?? self
    }
}
