import AppKit

final class ClockWindow: NSWindow {
    static let sizes: ClosedRange<CGFloat> = 120...800

    /// Whether the window has room for the Pomodoro block, below the dial.
    private var showsBlock: Bool

    init(view: NSView, showsBlock: Bool) {
        self.showsBlock = showsBlock
        super.init(contentRect: NSRect(x: 0, y: 0, width: 240, height: 240),
                   styleMask: .borderless, backing: .buffered, defer: false)
        title = "MOno"
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isReleasedWhenClosed = false
        // A widget is rarely the active app.
        allowsToolTipsWhenApplicationIsInactive = true
        contentView = view
        // force: without it, the saved size of a non-resizable window is ignored.
        if !setFrameUsingName("clock", force: true) || !NSScreen.screens.contains(where: { $0.visibleFrame.intersects(frame) }) {
            center()
        }
        // The saved height may come from the other state of the block.
        setDiameter(frame.width, around: midpoint)
        setFrameAutosaveName("clock")
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    /// Center of the dial, which fills the width at the top of the window.
    var midpoint: NSPoint { NSPoint(x: frame.midX, y: frame.maxY - frame.width / 2) }

    /// Adds or removes the block. The dial stays in place, unless the block
    /// would fall off the bottom of the screen.
    func setShowsBlock(_ on: Bool) {
        guard on != showsBlock else { return }
        showsBlock = on
        var center = midpoint
        if on, let screen {
            let extra = PomodoroView.extraHeight(under: frame.width)
            let missing = screen.visibleFrame.minY - (frame.minY - extra)
            center.y += min(max(missing, 0), extra)
        }
        setDiameter(frame.width, around: center)
    }

    /// Resizes around `center`. During a gesture, callers pass the center it
    /// started from: the window origin is rounded, so reading the center back
    /// at each step would make the clock drift.
    func setDiameter(_ value: CGFloat, around center: NSPoint) {
        let d = min(max(value, Self.sizes.lowerBound), Self.sizes.upperBound).rounded()
        let extra = showsBlock ? PomodoroView.extraHeight(under: d) : 0
        setFrame(NSRect(x: center.x - d / 2, y: center.y - d / 2 - extra, width: d, height: d + extra), display: true)
        invalidateShadow()
    }

    func apply(_ mode: WindowMode) {
        switch mode {
        case .floating:
            level = .floating
            collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        case .normal:
            level = .normal
            collectionBehavior = []
        case .desktop:
            level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
            collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        }
    }
}

final class ClockView: NSView {
    private let settings: Settings
    var makeMenu: (() -> NSMenu)?
    /// Pinch in progress: unrounded diameter, so that slow gestures add up.
    private var pinch: (center: NSPoint, diameter: CGFloat)?

    init(settings: Settings) {
        self.settings = settings
        super.init(frame: .zero)
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self))
    }

    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let dark = effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        let now = Date()
        Dial.draw(in: bounds, context: ctx, fraction: dayFraction(of: now),
                  style: settings.dialStyle(systemIsDark: dark), layout: settings.dialLayout, sky: settings.sky(at: now))
    }

    func refresh() {
        needsDisplay = true
        let time = settings.summary(at: Date())
        if toolTip != time { toolTip = time }
        setAccessibilityLabel(L("clock"))
        setAccessibilityValue(time)
    }

    override func viewDidChangeEffectiveAppearance() { needsDisplay = true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func menu(for event: NSEvent) -> NSMenu? { makeMenu?() }

    // MARK: Drag to move, pull the rim to resize

    private func distanceFromCenter(_ p: NSPoint) -> CGFloat { hypot(p.x - bounds.midX, p.y - bounds.midY) }
    private func isOnRim(_ event: NSEvent) -> Bool {
        distanceFromCenter(convert(event.locationInWindow, from: nil)) > bounds.width / 2 - 8
    }

    override func mouseDown(with event: NSEvent) {
        guard let window = window as? ClockWindow else { return }
        guard isOnRim(event) else { window.performDrag(with: event); return }
        let center = window.midpoint, diameter = window.frame.width
        func distance() -> CGFloat { hypot(NSEvent.mouseLocation.x - center.x, NSEvent.mouseLocation.y - center.y) }
        let start = distance()
        while let next = window.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]), next.type != .leftMouseUp {
            window.setDiameter(diameter + 2 * (distance() - start), around: center)
        }
    }

    override func magnify(with event: NSEvent) {
        guard let window = window as? ClockWindow else { return }
        var current = pinch ?? (window.midpoint, window.frame.width)
        let sizes = ClockWindow.sizes
        current.diameter = min(max(current.diameter * (1 + event.magnification), sizes.lowerBound), sizes.upperBound)
        window.setDiameter(current.diameter, around: current.center)
        pinch = event.phase.isDisjoint(with: [.ended, .cancelled]) ? current : nil
    }

    override func mouseMoved(with event: NSEvent) {
        guard isOnRim(event) else { NSCursor.arrow.set(); return }
        let p = convert(event.locationInWindow, from: nil)
        let horizontal = abs(p.x - bounds.midX) > abs(p.y - bounds.midY)
        (horizontal ? NSCursor.resizeLeftRight : NSCursor.resizeUpDown).set()
    }

    override func mouseExited(with event: NSEvent) { NSCursor.arrow.set() }
}
