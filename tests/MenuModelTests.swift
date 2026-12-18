// Checks for MenuModel.swift. Run with tests/run.sh (LogicTests.main calls run()).
import Foundation

enum MenuModelTests {
    static let ny = TimeZone(identifier: "America/New_York")!
    static let utc = TimeZone(identifier: "UTC")!
    static let us = Locale(identifier: "en_US")
    static let us12 = MenuClock(timeZone: ny, locale: us, hour24: false)
    static let us24 = MenuClock(timeZone: ny, locale: us, hour24: true)

    /// A fixed moment, written as a wall clock time in `tz` (New York unless given).
    static func at(_ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int, _ tz: TimeZone = ny) -> Date {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = tz
        return c.date(from: DateComponents(year: y, month: mo, day: d, hour: h, minute: mi))!
    }

    static func run() {
        durations()
        clockTimes()
        stateLines()
        tooltipsAndSymbols()
    }

    static func durations() {
        let d = MenuWords.duration
        let check = LogicTests.check
        check(d(0) == "less than a minute", "duration 0 s")
        check(d(59) == "less than a minute", "duration 59 s")
        check(d(-30) == "less than a minute", "duration negative (clock moved back)")
        check(d(.nan) == "less than a minute" && d(.infinity) == "less than a minute", "duration not a number")
        check(d(60) == "1 min", "duration 1 min")
        check(d(119) == "1 min", "duration rounds down, never seconds")
        check(d(3599) == "59 min", "duration 59 min")
        check(d(3600) == "1 h", "duration 1 h, no 0 min")
        check(d(3660) == "1 h 1 min", "duration 1 h 1 min")
        check(d(2 * 3600 + 10 * 60) == "2 h 10 min", "duration 2 h 10 min")
        check(d(86399) == "23 h 59 min", "duration just under a day")
        check(d(86400) == "1 day", "duration 1 day")
        check(d(86400 + 59 * 60) == "1 day", "duration 1 day, minutes dropped")
        check(d(86400 + 4 * 3600) == "1 day 4 h", "duration 1 day 4 h")
        check(d(2 * 86400 + 4 * 3600 + 30 * 60) == "2 days 4 h", "duration 2 days 4 h")
        check(d(45 * 86400) == "45 days", "duration 45 days")
        check(d(1e300) != "", "duration huge value doesn't crash")
    }

    static func clockTimes() {
        let check = LogicTests.check
        let now = at(2026, 12, 18, 23, 59)   // a Friday
        func t(_ date: Date, _ clock: MenuClock = us12, now: Date = now) -> String {
            MenuWords.clockTime(date, now: now, clock: clock)
        }
        check(t(at(2026, 12, 18, 15, 42)) == "3:42 PM", "clock 12 h afternoon")
        check(t(at(2026, 12, 18, 15, 42), us24) == "15:42", "clock 24 h afternoon")
        check(t(at(2026, 12, 18, 0, 5)) == "12:05 AM", "clock 12 h just after midnight")
        check(t(at(2026, 12, 18, 0, 5), us24) == "00:05", "clock 24 h just after midnight")
        check(t(at(2026, 12, 18, 12, 0)) == "12:00 PM", "clock 12 h noon")
        check(t(at(2026, 12, 18, 9, 7), us24) == "09:07", "clock 24 h morning, two digits")
        check(t(at(2026, 12, 18, 9, 7)) == "9:07 AM", "clock 12 h morning, one digit hour")
        // Day boundaries.
        check(t(at(2026, 12, 18, 0, 0)) == "12:00 AM", "clock midnight today: no day name")
        check(t(at(2026, 12, 17, 23, 50), now: at(2026, 12, 18, 0, 10)) == "Thu 11:50 PM", "clock just before midnight: day name")
        check(t(at(2026, 12, 17, 23, 50), us24, now: at(2026, 12, 18, 0, 10)) == "Thu 23:50", "clock just before midnight, 24 h")
        check(t(at(2026, 12, 14, 15, 42)) == "Mon 3:42 PM", "clock earlier this week")
        check(t(at(2026, 12, 12, 8, 0)) == "Sat 8:00 AM", "clock 6 days ago: day name")
        check(t(at(2026, 12, 11, 15, 42)) == "Dec 11 3:42 PM", "clock 7 days ago: date")
        check(t(at(2026, 11, 30, 15, 42), us24) == "Nov 30 15:42", "clock last month, 24 h")
        check(t(at(2026, 12, 19, 1, 0)) == "1:00 AM", "clock in the future (clock moved back): just the time")
        // The time zone decides the day and the hour.
        let late = at(2026, 12, 17, 23, 30, utc), next = at(2026, 12, 18, 0, 30, utc)
        check(t(late, MenuClock(timeZone: utc, locale: us, hour24: true), now: next) == "Thu 23:30", "clock UTC: yesterday")
        check(t(late, us12, now: next) == "6:30 PM", "clock New York: same instant is today")
        // Daylight saving starts in New York on Sun Mar 8, 2026: the day count still works.
        check(t(at(2026, 3, 7, 23, 0), now: at(2026, 3, 8, 3, 30)) == "Sat 11:00 PM", "clock across the DST change")
        // The language picks the AM/PM words.
        let gb = MenuClock(timeZone: ny, locale: Locale(identifier: "en_GB"), hour24: false)
        check(t(at(2026, 12, 18, 15, 42), gb).lowercased() == "3:42 pm", "clock en_GB 12 h")
        // The Mac's own settings: just has to give a usable answer.
        let system = MenuClock.system
        check(!MenuWords.clockTime(now, now: now, clock: system).isEmpty, "clock with the system settings")
    }

    static func stateLines() {
        let check = LogicTests.check
        let since = at(2026, 12, 18, 15, 42)
        func detail(_ awake: Bool, since: Date? = nil, low: Date? = nil, now: Date, _ clock: MenuClock = us12) -> String {
            MenuWords.stateDetail(awake: awake, awakeSince: since, lowBatterySwitchAt: low, now: now, clock: clock)
        }
        func oneLine(_ awake: Bool, since: Date? = nil, low: Date? = nil, now: Date) -> String {
            MenuWords.stateOneLine(awake: awake, awakeSince: since, lowBatterySwitchAt: low, now: now)
        }
        check(MenuWords.stateTitle(awake: true) == "Awake: lid can close", "state title awake")
        check(MenuWords.stateTitle(awake: false) == "Normal sleep", "state title normal")
        check(MenuWords.toggleTitle(awake: true) == "Allow Sleep Again", "switch title awake")
        check(MenuWords.toggleTitle(awake: false) == "Keep Awake with Lid Closed", "switch title normal")

        // Awake.
        check(detail(true, since: since, now: since.addingTimeInterval(30)) == "Just now", "awake under a minute: just now")
        check(detail(true, since: since, now: since) == "Just now", "awake this second: just now")
        check(detail(true, since: since, now: since.addingTimeInterval(-600)) == "Just now", "awake since the future: just now")
        check(detail(true, since: since, now: since.addingTimeInterval(5 * 60)) == "Since 3:42 PM, 5 min", "awake minutes only")
        check(detail(true, since: since, now: since.addingTimeInterval(2 * 3600 + 10 * 60)) == "Since 3:42 PM, 2 h 10 min", "awake hours")
        check(detail(true, since: since, now: since.addingTimeInterval(2 * 3600 + 10 * 60), us24) == "Since 15:42, 2 h 10 min", "awake hours, 24 h")
        check(detail(true, since: at(2026, 12, 14, 15, 42), now: at(2026, 12, 16, 19, 50)) == "Since Mon 3:42 PM, 2 days 4 h", "awake for days")
        check(detail(true, since: at(2026, 12, 17, 23, 30), now: at(2026, 12, 18, 0, 15)) == "Since Thu 11:30 PM, 45 min", "awake past midnight")
        check(detail(true, now: since) == "", "awake with nothing saved: no second line")
        check(detail(true, since: since, low: since, now: since.addingTimeInterval(600)) == "Since 3:42 PM, 10 min", "awake ignores the low-battery time")

        // Normal sleep.
        check(detail(false, now: since) == "", "normal: no second line")
        check(detail(false, since: since, now: since) == "", "normal: an old awake time is not shown")
        check(detail(false, low: since, now: since.addingTimeInterval(600)) == "Battery low, switched back at 3:42 PM", "normal after low battery")
        check(detail(false, low: since, now: since.addingTimeInterval(600), us24) == "Battery low, switched back at 15:42", "normal after low battery, 24 h")
        check(detail(false, low: at(2026, 12, 17, 23, 58), now: at(2026, 12, 18, 7, 0)) == "Battery low, switched back at Thu 11:58 PM", "normal after low battery, yesterday")

        // One line, for macOS before 14.4.
        check(oneLine(true, since: since, now: since.addingTimeInterval(30)) == "Awake: lid can close", "one line awake, just now")
        check(oneLine(true, since: since, now: since.addingTimeInterval(7800)) == "Awake: lid can close, 2 h 10 min", "one line awake")
        check(oneLine(true, now: since) == "Awake: lid can close", "one line awake, nothing saved")
        check(oneLine(false, now: since) == "Normal sleep", "one line normal")
        check(oneLine(false, low: since, now: since) == "Normal sleep, battery was low", "one line normal after low battery")
        check(oneLine(true, since: at(2026, 1, 1, 0, 0), now: at(2026, 12, 31, 23, 59)).count <= 36, "one line stays short")
    }

    static func tooltipsAndSymbols() {
        let check = LogicTests.check
        let hint = "Click to switch. Right-click for the menu."
        check(MenuWords.buttonTip(awake: true, detail: "Since 3:42 PM, 2 h 10 min")
              == "Awake: lid can close\nSince 3:42 PM, 2 h 10 min\n" + hint, "button tip awake")
        check(MenuWords.buttonTip(awake: false, detail: "") == "Normal sleep\n" + hint, "button tip normal: no empty line")
        check(MenuWords.buttonTip(awake: false, detail: "Battery low, switched back at 3:42 PM")
              == "Normal sleep\nBattery low, switched back at 3:42 PM\n" + hint, "button tip after low battery")
        check(MenuWords.lowBatteryTip.contains("\(menuLowBatteryPercent)% or less"), "low battery tip has the number")
        check(MenuWords.loginTip(needsApproval: true) != MenuWords.loginTip(needsApproval: false), "login tip says when it needs approval")

        // Every user-facing word: no em-dashes, no empty tooltips.
        var words: [String] = [MenuWords.lightsTip, MenuWords.lowBatteryTip, MenuWords.helpTip]
        for a in [true, false] {
            words += [MenuWords.stateTitle(awake: a), MenuWords.faceLabel(awake: a), MenuWords.toggleTitle(awake: a),
                      MenuWords.stateTip(awake: a), MenuWords.toggleTip(awake: a), MenuWords.quitTip(awake: a),
                      MenuWords.loginTip(needsApproval: a)]
        }
        check(words.allSatisfy { !$0.isEmpty && !$0.contains("\u{2014}") }, "menu words: none empty, no em-dash")

        // One symbol per row, all different, never a moon.
        let names = MenuRow.allCases.map(menuSymbol)
        check(names.count == 7 && Set(names).count == 7, "one symbol per row, all different")
        check(menuSymbol(.state) == "laptopcomputer", "state row symbol is the laptop")
        check(names.allSatisfy { !$0.contains("moon") && !$0.contains("sleep") && !$0.contains("zzz") }, "no moon symbols")
    }
}
