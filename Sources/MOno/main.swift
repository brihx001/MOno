import AppKit
import Combine
import SwiftUI
import UserNotifications

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = Settings()
    private lazy var pomodoro = Pomodoro(settings: settings)
    private lazy var view = ClockView(settings: settings)
    private lazy var block = PomodoroView(settings: settings, pomodoro: pomodoro)
    private lazy var container = ClockContainer(clock: view, block: block)
    private let alerts = PomodoroAlerts()
    private lazy var window = makeWindow()
    private var settingsWindow: NSWindow?
    private var timer: Timer?
    private var subscriptions: Set<AnyCancellable> = []

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(settings.showInDock ? .regular : .accessory)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = mainMenu()
        view.makeMenu = { [unowned self] in contextMenu() }
        block.makeMenu = view.makeMenu
        UNUserNotificationCenter.current().delegate = alerts

        pomodoro.objectWillChange.sink { [unowned self] in block.refresh() }.store(in: &subscriptions)
        pomodoro.onFinish = { [unowned self] finished in
            PomodoroAlerts.play(settings.pomodoroSound)
            if settings.pomodoroNotify {
                PomodoroAlerts.notify(finished: finished, next: pomodoro.phase, minutes: pomodoro.minutes(of: pomodoro.phase))
            }
        }
        settings.$showPomodoro.dropFirst().removeDuplicates().receive(on: DispatchQueue.main).sink { [unowned self] in
            // A hidden timer must not ring.
            if !$0 { pomodoro.reset() }
            window.setShowsBlock($0)
        }.store(in: &subscriptions)

        settings.$windowMode.dropFirst().sink { [unowned self] in window.apply($0) }.store(in: &subscriptions)
        settings.$clickThrough.dropFirst().removeDuplicates().receive(on: DispatchQueue.main)
            .sink { [unowned self] in setClickThrough($0) }.store(in: &subscriptions)
        settings.$showInDock.removeDuplicates().dropFirst().sink { [unowned self] in
            NSApp.setActivationPolicy($0 ? .regular : .accessory)
            // Changing the policy deactivates the app: keep the settings in front.
            DispatchQueue.main.async { if self.settingsWindow?.isVisible == true { self.openSettings() } }
        }.store(in: &subscriptions)
        settings.$language.removeDuplicates().dropFirst().receive(on: DispatchQueue.main).sink { [unowned self] _ in
            NSApp.mainMenu = mainMenu()
            settingsWindow?.title = L("settings.title")
        }.store(in: &subscriptions)
        // objectWillChange fires before the change: redraw on the next turn.
        settings.objectWillChange.receive(on: DispatchQueue.main)
            .sink { [unowned self] in
                // The shadow would show through a translucent background.
                window.hasShadow = settings.transparency == 0
                view.refresh()
                block.refresh()
            }.store(in: &subscriptions)

        // The hand moves 0.25 degree per minute: every 10 s is enough.
        let timer = Timer(timeInterval: 10, repeats: true) { [unowned self] _ in view.refresh() }
        timer.tolerance = 2
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        for name in [Notification.Name.NSSystemClockDidChange, .NSSystemTimeZoneDidChange] {
            NotificationCenter.default.publisher(for: name).receive(on: DispatchQueue.main)
                .sink { [unowned self] _ in view.refresh() }.store(in: &subscriptions)
        }
        NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didWakeNotification)
            .sink { [unowned self] _ in
                view.refresh()
                pomodoro.tick()
            }.store(in: &subscriptions)

        view.refresh()
        window.makeKeyAndOrderFront(nil)
    }

    /// Relaunching the app opens the settings: the only way in when the clock
    /// is hidden and the Dock icon is turned off.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        window.orderFront(nil)
        openSettings()
        return false
    }

    private func makeWindow() -> ClockWindow {
        let window = ClockWindow(view: container, showsBlock: settings.showPomodoro)
        window.apply(settings.windowMode)
        window.hasShadow = settings.transparency == 0
        // Only ever set to true, see setClickThrough.
        if settings.clickThrough { window.ignoresMouseEvents = true }
        return window
    }

    /// Once `ignoresMouseEvents` has been assigned, even to false, macOS no
    /// longer lets clicks through transparent pixels, and the corners around the
    /// dial would block them. Turning the option off thus needs a new window.
    private func setClickThrough(_ on: Bool) {
        if on {
            window.ignoresMouseEvents = true
            return
        }
        let old = window
        old.setFrameAutosaveName("")
        old.contentView = nil
        old.orderOut(nil)
        window = makeWindow()
        window.orderFront(nil)
    }

    @objc private func openSettings() {
        if settingsWindow == nil {
            let w = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(settings: settings, pomodoro: pomodoro)))
            w.styleMask = [.titled, .closable]
            w.isReleasedWhenClosed = false
            // The size is only known after the SwiftUI layout.
            w.setContentSize(SettingsView.size)
            w.center()
            settingsWindow = w
        }
        settingsWindow?.title = L("settings.title")
        // Stay reachable above the floating clock.
        settingsWindow?.level = .floating
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    // MARK: Menus

    private func item(_ title: String, _ action: Selector, key: String = "", value: Any? = nil, on: Bool = false) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
        i.target = self
        i.representedObject = value
        i.state = on ? .on : .off
        return i
    }

    private func submenu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
        let parent = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        parent.submenu = NSMenu(title: title)
        parent.submenu?.items = items
        return parent
    }

    private func contextMenu() -> NSMenu {
        let menu = NSMenu()
        menu.items = [
            submenu(L("theme"), Theme.allCases.filter { $0 != .illustrated }.map {
                item($0.label, #selector(pickTheme), value: $0, on: $0 == settings.theme)
            } + [backdropMenu()] + (settings.savedThemes.isEmpty ? [] : [.separator()]) + settings.savedThemes.map {
                item($0.name, #selector(pickSavedTheme), value: $0)
            }),
            submenu(L("window"), WindowMode.allCases.map {
                item($0.label, #selector(pickMode), value: $0, on: $0 == settings.windowMode)
            }),
            submenu(L("size"), [(L("size.small"), 160), (L("size.medium"), 240), (L("size.large"), 360)].map { (name, size) in
                item(name, #selector(pickSize), value: CGFloat(size), on: window.frame.width == CGFloat(size))
            }),
            submenu(L("pomodoro"), [item(L("pomodoro.show"), #selector(showPomodoro), on: settings.showPomodoro)]
                + (settings.showPomodoro ? [
                    .separator(),
                    item(L(pomodoro.isRunning ? "pomodoro.pause" : "pomodoro.start"), #selector(togglePomodoro)),
                    item(L("pomodoro.skip"), #selector(skipPomodoro)),
                    item(L("pomodoro.reset"), #selector(resetPomodoro)),
                ] : [])),
            .separator(),
            item(L("menu.settings"), #selector(openSettings), key: ","),
            NSMenuItem(title: L("menu.quit"), action: #selector(NSApplication.terminate), keyEquivalent: "q"),
        ]
        return menu
    }

    private func backdropMenu() -> NSMenuItem {
        let current = settings.theme == .illustrated ? settings.backdrop : nil
        let menu = submenu(Theme.illustrated.label, Backdrop.allCases.map {
            item($0.label, #selector(pickBackdrop), value: $0, on: $0 == current)
        })
        menu.state = current == nil ? .off : .on
        return menu
    }

    private func mainMenu() -> NSMenu {
        let main = NSMenu()
        main.addItem(submenu("MOno", [
            NSMenuItem(title: L("menu.about"), action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: ""),
            .separator(),
            item(L("menu.settings"), #selector(openSettings), key: ","),
            .separator(),
            NSMenuItem(title: L("menu.hide"), action: #selector(NSApplication.hide), keyEquivalent: "h"),
            NSMenuItem(title: L("menu.quit"), action: #selector(NSApplication.terminate), keyEquivalent: "q"),
        ]))
        // Without this menu, editing shortcuts do not reach text fields.
        main.addItem(submenu(L("menu.edit"), [
            NSMenuItem(title: L("menu.cut"), action: #selector(NSText.cut), keyEquivalent: "x"),
            NSMenuItem(title: L("menu.copy"), action: #selector(NSText.copy(_:)), keyEquivalent: "c"),
            NSMenuItem(title: L("menu.paste"), action: #selector(NSText.paste), keyEquivalent: "v"),
            NSMenuItem(title: L("menu.selectAll"), action: #selector(NSText.selectAll), keyEquivalent: "a"),
        ]))
        return main
    }

    @objc private func pickTheme(_ sender: NSMenuItem) { settings.choose(sender.representedObject as! Theme) }
    @objc private func pickBackdrop(_ sender: NSMenuItem) { settings.choose(.illustrated, backdrop: sender.representedObject as? Backdrop) }
    @objc private func pickSavedTheme(_ sender: NSMenuItem) { settings.apply(sender.representedObject as! SavedTheme) }
    @objc private func pickMode(_ sender: NSMenuItem) { settings.windowMode = sender.representedObject as! WindowMode }
    @objc private func showPomodoro() { settings.showPomodoro.toggle() }
    @objc private func togglePomodoro() { pomodoro.toggle() }
    @objc private func skipPomodoro() { pomodoro.skip() }
    @objc private func resetPomodoro() { pomodoro.reset() }
    @objc private func pickSize(_ sender: NSMenuItem) { window.setDiameter(sender.representedObject as! CGFloat, around: window.midpoint) }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
