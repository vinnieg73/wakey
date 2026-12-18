// The words the menu shows (titles, the state line, times), kept free of AppKit
// so tests/run.sh can build and check them on their own.
import Foundation

/// The low-battery level for the menu's words. The power side has the real one (`lowBatteryPercent` in
/// PowerLogic.swift, on another branch for now): when the branches meet, point this at it.
let menuLowBatteryPercent = 10

/// The rows of the menu, top to bottom.
enum MenuRow: CaseIterable { case state, toggle, lights, lowBattery, login, help, quit }

/// The SF Symbol for each row, all in one place. Gray template images, tinted like the text.
/// All of these are in SF Symbols 1 (macOS 11). A name that doesn't exist just leaves the row without an image.
/// Never a moon (no `moon.*`, no `powersleep`).
func menuSymbol(_ row: MenuRow) -> String {
    switch row {
    case .state: return "laptopcomputer"
    case .toggle: return "power"
    case .lights: return "lightbulb.slash"
    case .lowBattery: return "battery.25"
    case .login: return "arrow.right.circle"
    case .help: return "questionmark.circle"
    case .quit: return "xmark.circle"
    }
}

/// How to write a clock time: the time zone, the language (for AM/PM and day names) and 12 or 24 hours.
struct MenuClock {
    var timeZone: TimeZone
    var locale: Locale
    var hour24: Bool

    /// This Mac's own settings, following changes (travel, the 24-hour switch in System Settings).
    static var system: MenuClock {
        let locale = Locale.autoupdatingCurrent
        let hours = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: locale) ?? "h a"
        return MenuClock(timeZone: .autoupdatingCurrent, locale: locale, hour24: !hours.contains("a"))
    }

    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = timeZone
        c.locale = locale
        return c
    }
}

enum MenuWords {
    /// The first row: what Wakey is doing.
    static func stateTitle(awake: Bool) -> String { awake ? "Awake: lid can close" : "Normal sleep" }

    /// What VoiceOver reads for the face in the menu bar.
    static func faceLabel(awake: Bool) -> String { awake ? "Staying awake with lid closed" : "Normal sleep" }

    /// The switch row.
    static func toggleTitle(awake: Bool) -> String { awake ? "Allow Sleep Again" : "Keep Awake with Lid Closed" }

    /// How long, in whole minutes, hours and days, never seconds: "5 min", "2 h 10 min", "3 h", "2 days 4 h".
    /// Under a minute: "less than a minute".
    static func duration(_ seconds: TimeInterval) -> String {
        let minutes = seconds.isFinite ? Int(min(max(0, seconds), 1e12) / 60) : 0   // clamped: Int() traps on huge values
        let (days, hours, mins) = (minutes / 1440, minutes / 60 % 24, minutes % 60)
        if days > 0 { return (days == 1 ? "1 day" : "\(days) days") + (hours > 0 ? " \(hours) h" : "") }
        if hours > 0 { return "\(hours) h" + (mins > 0 ? " \(mins) min" : "") }
        return minutes > 0 ? "\(mins) min" : "less than a minute"
    }

    /// A clock time, "3:42 PM" or "15:42". Today: just the time. The 6 days before: "Mon 3:42 PM".
    /// Longer ago: "Dec 11 3:42 PM".
    static func clockTime(_ date: Date, now: Date, clock: MenuClock) -> String {
        let cal = clock.calendar
        let c = cal.dateComponents([.hour, .minute, .weekday, .month, .day], from: date)
        let (h, m) = (c.hour ?? 0, c.minute ?? 0)
        let mm = m < 10 ? "0\(m)" : "\(m)"
        let time = clock.hour24
            ? (h < 10 ? "0\(h)" : "\(h)") + ":" + mm
            : "\(h % 12 == 0 ? 12 : h % 12):\(mm) " + (h < 12 ? cal.amSymbol : cal.pmSymbol)
        let daysAgo = cal.dateComponents([.day], from: cal.startOfDay(for: date), to: cal.startOfDay(for: now)).day ?? 0
        if daysAgo <= 0 { return time }
        if daysAgo < 7 { return cal.shortWeekdaySymbols[(c.weekday ?? 1) - 1] + " " + time }
        return cal.shortMonthSymbols[(c.month ?? 1) - 1] + " \(c.day ?? 1) " + time
    }

    /// The state row's second line. Awake: "Since 3:42 PM, 2 h 10 min" ("Just now" for the first minute).
    /// Normal sleep: empty, or when the low-battery rule switched back: "Battery low, switched back at 3:42 PM".
    static func stateDetail(awake: Bool, awakeSince: Date?, lowBatterySwitchAt: Date?, now: Date, clock: MenuClock) -> String {
        if awake {
            guard let since = awakeSince else { return "" }
            let elapsed = now.timeIntervalSince(since)
            if elapsed < 60 { return "Just now" }
            return "Since \(clockTime(since, now: now, clock: clock)), \(duration(elapsed))"
        }
        guard let at = lowBatterySwitchAt else { return "" }
        return "Battery low, switched back at \(clockTime(at, now: now, clock: clock))"
    }

    /// The state row in one line, for macOS before 14.4 (no second line in menus there). Kept short:
    /// "Awake: lid can close, 2 h 10 min", "Normal sleep, battery was low". The tooltip has the full detail.
    static func stateOneLine(awake: Bool, awakeSince: Date?, lowBatterySwitchAt: Date?, now: Date) -> String {
        let title = stateTitle(awake: awake)
        if awake {
            guard let since = awakeSince, now.timeIntervalSince(since) >= 60 else { return title }
            return "\(title), \(duration(now.timeIntervalSince(since)))"
        }
        return lowBatterySwitchAt == nil ? title : "\(title), battery was low"
    }

    /// The menu bar button's tooltip: the state, its second line (if any), then what clicking does.
    static func buttonTip(awake: Bool, detail: String) -> String {
        ([stateTitle(awake: awake)] + (detail.isEmpty ? [] : [detail]) + ["Click to switch. Right-click for the menu."])
            .joined(separator: "\n")
    }

    // Tooltips for the rows: what each one does, in plain words.

    static func stateTip(awake: Bool) -> String {
        awake ? "The Mac stays awake, even with the lid closed." : "The Mac sleeps like any other Mac."
    }

    static func toggleTip(awake: Bool) -> String {
        awake ? "Switches back to normal sleep. Same as clicking the face."
              : "Keeps the Mac awake when you close the lid. Same as clicking the face."
    }

    static let lightsTip = "While awake, closing the lid turns off the screen and the keyboard light, which locks the Mac."

    static let lowBatteryTip = "On battery at \(menuLowBatteryPercent)% or less, Wakey switches back to normal sleep, "
        + "so the Mac can't run empty in a bag."

    static func loginTip(needsApproval: Bool) -> String {
        needsApproval ? "Needs your OK in System Settings > General > Login Items. Click to open it."
                      : "Starts Wakey when you log in."
    }

    static let helpTip = "What the faces and the menu items do, and the version."

    static func quitTip(awake: Bool) -> String {
        awake ? "Switches back to normal sleep, then quits." : "Quits Wakey. The Mac keeps sleeping as usual."
    }
}
