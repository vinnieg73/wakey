// Wakey's decision rules, kept free of AppKit so tests/run.sh can build and check them on their own.
import Foundation

enum SwitchResult { case done, cancelled, failed, pmsetFailed, ruleOverridden }

/// True when stderr from `sudo -n` is sudo itself refusing (it wants a password, or no rule allows
/// the command), not an error printed by pmset.
func sudoRefused(_ stderr: String) -> Bool {
    let s = stderr.lowercased()
    return s.contains("password")                          // "sudo: a password is required"
        || s.contains("not allowed to execute")            // "Sorry, user x is not allowed to execute ..."
        || s.contains("sudoers")              // a rule file sudo rejects: "/etc/sudoers.d/x is mode 0644, should be 0440",
                                              // "no valid sudoers sources found", "parse error in /etc/sudoers.d/x"
        || s.contains("syntax error")
        || s.contains("policy plugin")        // "unable to initialize policy plugin"
        // Other "sudo: ..." lines can be warnings ("unable to resolve host"), with pmset still run.
}

/// After `sudo -n pmset` failed: the failure is pmset's own only when Wakey's rule file (or the legacy one)
/// is there and sudo did not refuse. Anything else needs the password prompt and the rule (re)installed.
func failureNeedsRule(ruleFileExists: Bool, sudoStderr: String) -> Bool {
    !ruleFileExists || sudoRefused(sudoStderr)
}

/// After the rule was just installed and `sudo -n pmset` still failed.
func resultAfterInstall(sudoStderr: String) -> SwitchResult {
    sudoRefused(sudoStderr) ? .ruleOverridden : .pmsetFailed   // refused: a later sudoers rule wins over Wakey's
}

enum ClickAction: Equatable { case toggle, menu, ignore }

/// What a press on the menu bar button does. `mouseUp`: the app's current event is a mouse-up.
/// `otherWindow`: that event belongs to another window (an alert's button). `seenBefore`: the same event
/// already reached the button once. An accessibility (VoiceOver) press has no event of its own and
/// leaves the last handled event in place, so only a new mouse-up on the button is treated as a click:
/// everything else switches, with no queued-click or Control check.
func clickAction(mouseUp: Bool, otherWindow: Bool, seenBefore: Bool, right: Bool, control: Bool,
                 time: TimeInterval, ignoreUntil: TimeInterval) -> ClickAction {
    guard mouseUp, !otherWindow, !seenBefore else { return .toggle }
    if right || control { return .menu }
    return time < ignoreUntil ? .ignore : .toggle   // queued behind the password box or the alert
}

/// After a click: turn the lights off right away when awake mode just went on with the lid already
/// shut (clamshell mode), since no lid-close is coming to do it. lightsOff() still checks the setting.
func lightsOffAfterSwitch(result: SwitchResult, nowAwake: Bool, lidShut: Bool) -> Bool {
    result == .done && nowAwake && lidShut
}

/// The menu's Quit row. Quitting from the menu while awake mode is on switches back to normal sleep
/// first (quitFromMenu in AppDelegate.swift), and the row says so.
func quitTitle(awake: Bool) -> String { awake ? "Quit and Allow Sleep Again" : "Quit Wakey" }

/// After the menu's Quit tried to switch sleep back on: anything but a clean switch gets a warning before
/// quitting, since the Mac would stay unable to sleep with no icon left to switch it back.
func quitNeedsWarning(_ result: SwitchResult) -> Bool { result != .done }

/// In normal mode the keyboard and screen levels are read every this many lid checks (seconds),
/// not every second. Awake mode reads every second, since that's when Lights Off restores them.
let normalModeReadEvery = 5

/// Whether this lid check (one a second, counted by `tick`) also reads and remembers the light levels.
func readLevelsNow(tick: Int, awake: Bool) -> Bool {
    awake || tick % normalModeReadEvery == 0
}

/// macOS dims the screen only after a stretch with no input (before display sleep), and nobody changes
/// the brightness without input, so a screen reading taken after this much idle time is not kept.
let idleBeforeDim: Double = 30   // display sleep is at least 1 minute of idle, and the dim comes shortly before it

/// Whether a screen brightness reading is worth keeping as the level to come back to.
func screenReadingUsable(idleSeconds: Double, displayAsleep: Bool) -> Bool {
    !displayAsleep && idleSeconds < idleBeforeDim
}

// ---- Settings backups (Version 1.3): Settings.registerDefaults() leaves a copy of the old settings ----
// ---- behind whenever the app's version changes. These are the parts that decide; Settings.swift does the files. ----

enum SettingsBackupStep: Equatable { case nothing, recordVersion, backUpThenRecord }

/// What a launch does about the settings backup.
/// `appVersion`: this app's version (nil outside an app bundle). `lastRunVersion`: the version saved at the last
/// launch (nil before 1.3, which counts as "upgraded from an older version"). `hasBundleID`: false for the tests and
/// tools, which have no settings of their own. `savedCount`: how many settings are saved (0 on a brand-new install:
/// nothing to back up, but the version is still recorded).
func settingsBackupStep(appVersion: String?, lastRunVersion: String?, hasBundleID: Bool, savedCount: Int) -> SettingsBackupStep {
    guard hasBundleID, let v = appVersion, !v.isEmpty, v != lastRunVersion else { return .nothing }
    return savedCount == 0 ? .recordVersion : .backUpThenRecord
}

/// How many settings backups are kept. Older ones are deleted.
let settingsBackupsKept = 10

/// The backup's file name, e.g. "settings-20261218-204203Z-before-1.3.plist". The time is UTC (the Z), so the
/// names sort in time order whatever the time zone. Anything odd in the version becomes "_".
func settingsBackupName(date: Date, newVersion: String) -> String {
    let f = DateFormatter()
    f.calendar = Calendar(identifier: .gregorian)
    f.locale = Locale(identifier: "en_US_POSIX")
    f.timeZone = TimeZone(secondsFromGMT: 0)
    f.dateFormat = "yyyyMMdd-HHmmss"
    let version = String(newVersion.map { backupVersionCharOK($0) ? $0 : "_" })
    return "settings-\(f.string(from: date))Z-before-\(version).plist"
}

private func backupVersionCharOK(_ c: Character) -> Bool {
    c.isASCII && (c.isLetter || c.isNumber || c == "." || c == "-" || c == "_")
}

/// True only for a name settingsBackupName() makes. Nothing else in the folder is ever deleted.
func isSettingsBackupName(_ name: String) -> Bool {
    let prefix = "settings-", suffix = ".plist", stamp = Array("dddddddd-ddddddZ-before-")
    guard name.hasPrefix(prefix), name.hasSuffix(suffix) else { return false }
    let body = Array(name.dropFirst(prefix.count).dropLast(suffix.count))   // "20261218-204203Z-before-1.3"
    guard body.count > stamp.count else { return false }                    // the version can't be empty
    for (c, p) in zip(body, stamp) {
        if p == "d" { guard c.isASCII && c.isNumber else { return false } } else if c != p { return false }
    }
    return body.dropFirst(stamp.count).allSatisfy(backupVersionCharOK)
}

/// Which backups to delete so that only the newest `keep` stay. Only backup names count (isSettingsBackupName), and
/// the time in the name decides, not the file dates. `justWritten` is never deleted, even if the clock was wrong.
func settingsBackupsToDelete(_ names: [String], justWritten: String? = nil, keep: Int = settingsBackupsKept) -> [String] {
    let others = names.filter { isSettingsBackupName($0) && $0 != justWritten }.sorted(by: >)   // newest first
    let keepOthers = justWritten == nil ? keep : keep - 1
    return Array(others.dropFirst(max(keepOthers, 0)))
}
