import AppKit
import UserNotifications

enum PomodoroPhase: String {
    case focus, shortBreak, longBreak
    var label: String { L("pomodoro.\(rawValue)") }
}

/// Focus sessions and breaks. The state lives as long as the app: quitting
/// starts over.
final class Pomodoro: ObservableObject {
    private let settings: Settings
    private let clock: () -> Double
    /// Called with the phase that has just run to its end, once the next one is set.
    var onFinish: ((PomodoroPhase) -> Void)?

    private(set) var phase = PomodoroPhase.focus
    /// Focus sessions completed since the last long break.
    private(set) var completed = 0

    /// Length of the phase in seconds, fixed when it starts: changing the
    /// settings only affects phases that have not started.
    private var length: Double?
    private var elapsed = 0.0
    private var resumedAt: Double?

    private var timer: Timer?
    private var activity: NSObjectProtocol?

    init(settings: Settings, clock: @escaping () -> Double = Pomodoro.uptime) {
        self.settings = settings
        self.clock = clock
    }

    /// Seconds since launch, sleep included. Unlike `Date`, it ignores changes
    /// of the system clock.
    private static let origin = ContinuousClock.now
    static func uptime() -> Double { origin.duration(to: .now) / .seconds(1) }

    var isRunning: Bool { resumedAt != nil }
    /// Whether there is anything to reset.
    var isPristine: Bool { phase == .focus && completed == 0 && length == nil }

    var total: Double { length ?? Double(minutes(of: phase) * 60) }
    var remaining: Double { max(0, total - elapsed - (resumedAt.map { clock() - $0 } ?? 0)) }
    var progress: Double { 1 - remaining / total }

    func minutes(of phase: PomodoroPhase) -> Int {
        switch phase {
        case .focus: settings.pomodoroFocus
        case .shortBreak: settings.pomodoroShortBreak
        case .longBreak: settings.pomodoroLongBreak
        }
    }

    /// "Focus 2/4", or the name of the break.
    var title: String {
        guard phase == .focus else { return phase.label }
        let sessions = settings.pomodoroSessions
        return "\(phase.label) \(min(completed + 1, sessions))/\(sessions)"
    }

    /// Remaining time, "24:59".
    var time: String {
        let s = Int(remaining.rounded(.up))
        return String(format: "%02d:%02d", s / 60, s % 60)
    }

    // MARK: Controls

    func toggle() { isRunning ? pause() : start() }

    func start() {
        guard !isRunning else { return }
        length = total
        resumedAt = clock()
        changed()
    }

    func pause() {
        guard let since = resumedAt else { return }
        elapsed += clock() - since
        resumedAt = nil
        changed()
    }

    /// Goes to the next phase, which runs if this one was running. A skipped
    /// focus session does not count towards the long break.
    func skip() {
        advance(running: isRunning)
    }

    func reset() {
        phase = .focus
        completed = 0
        prepare(running: false)
    }

    /// Ends the phase if its time is up. Also called on wake, as timers do not
    /// advance during sleep.
    func tick() {
        guard isRunning, remaining <= 0 else { return changed() }
        let finished = phase
        if finished == .focus { completed += 1 }
        advance(running: finished == .focus ? settings.pomodoroAutoBreak : settings.pomodoroAutoFocus)
        onFinish?(finished)
    }

    private func advance(running: Bool) {
        switch phase {
        case .focus: phase = completed >= settings.pomodoroSessions ? .longBreak : .shortBreak
        case .shortBreak: phase = .focus
        case .longBreak:
            phase = .focus
            completed = 0
        }
        prepare(running: running)
    }

    private func prepare(running: Bool) {
        length = nil
        elapsed = 0
        resumedAt = nil
        if running { start() } else { changed() }
    }

    private func changed() {
        timer?.invalidate()
        timer = nil
        if isRunning {
            // Wake up just after the displayed second changes.
            let left = remaining
            let next = Timer(timeInterval: left - (left.rounded(.up) - 1) + 0.005, repeats: false) { [unowned self] _ in tick() }
            RunLoop.main.add(next, forMode: .common)
            timer = next
            // Otherwise App Nap could delay the end of the phase.
            activity = activity ?? ProcessInfo.processInfo.beginActivity(
                options: .userInitiatedAllowingIdleSystemSleep, reason: "Pomodoro")
        } else if let running = activity {
            ProcessInfo.processInfo.endActivity(running)
            activity = nil
        }
        objectWillChange.send()
    }
}

/// Sound and notification at the end of a phase.
final class PomodoroAlerts: NSObject, UNUserNotificationCenterDelegate {
    static let sounds = ((try? FileManager.default.contentsOfDirectory(atPath: "/System/Library/Sounds")) ?? [])
        .map { ($0 as NSString).deletingPathExtension }.sorted()

    static func play(_ sound: String) {
        guard !sound.isEmpty, let sound = NSSound(named: sound) else { return }
        sound.stop()
        sound.play()
    }

    static func notify(finished: PomodoroPhase, next: PomodoroPhase, minutes: Int) {
        let content = UNMutableNotificationContent()
        content.title = L(finished == .focus ? "pomodoro.focusOver" : "pomodoro.breakOver")
        content.body = "\(next.label), \(minutes) min"
        // A single identifier: a new notification replaces the previous one.
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "pomodoro", content: content, trigger: nil))
    }

    /// Shows the banner even when MOno is the active app.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list])
    }
}
