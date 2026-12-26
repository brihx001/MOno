import AppKit

final class ClockWindow: NSWindow {
    static let sizes: ClosedRange<CGFloat> = 120...800

    init(view: ClockView) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 240, height: 240),
                   styleMask: .borderless, backing: .buffered, defer: false)
        title = "MOno"
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isReleasedWhenClosed = false
        contentView = view
        // force: without it, the saved size of a non-resizable window is ignored.
        if !setFrameUsingName("clock", force: true) || !NSScreen.screens.contains(where: { $0.visibleFrame.intersects(frame) }) {
            center()
        }
        setFrameAutosaveName("clock")
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    /// Resizes around the center, without moving the clock.
    func setDiameter(_ value: CGFloat) {
        let d = min(max(value, Self.sizes.lowerBound), Self.sizes.upperBound).rounded()
        setFrame(NSRect(x: frame.midX - d / 2, y: frame.midY - d / 2, width: d, height: d), display: true)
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

    init(settings: Settings) {
        self.settings = settings
        super.init(frame: .zero)
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let dark = effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        let now = Date()
        Dial.draw(in: bounds, context: ctx, fraction: dayFraction(of: now),
                  style: settings.dialStyle(systemIsDark: dark), sky: settings.sky(at: now))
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
        while let next = window.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]), next.type != .leftMouseUp {
            let mouse = NSEvent.mouseLocation
            window.setDiameter(2 * hypot(mouse.x - window.frame.midX, mouse.y - window.frame.midY))
        }
    }

    override func magnify(with event: NSEvent) {
        (window as? ClockWindow)?.setDiameter(frame.width * (1 + event.magnification))
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self))
    }

    override func mouseMoved(with event: NSEvent) {
        guard isOnRim(event) else { NSCursor.arrow.set(); return }
        let p = convert(event.locationInWindow, from: nil)
        let horizontal = abs(p.x - bounds.midX) > abs(p.y - bounds.midY)
        (horizontal ? NSCursor.resizeLeftRight : NSCursor.resizeUpDown).set()
    }

    override func mouseExited(with event: NSEvent) { NSCursor.arrow.set() }
}
