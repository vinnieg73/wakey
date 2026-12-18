// Checks for Logic.swift, and the starting point for the other test files (they call LogicTests.check).
// Run with tests/run.sh. Exits 1 if any check fails.
import Foundation

@main
enum LogicTests {
    static var failures = 0
    static var passes = 0

    static func check(_ ok: Bool, _ name: String) {
        if ok { passes += 1 } else { failures += 1; print("FAIL: \(name)") }
    }

    static func main() {
        sudoCheck()
        clicks()
        switchWithLidShut()
        polling()
        dimmedScreen()
        quitting()
        settingsBackups()
        PowerLogicTests.run()   // tests/PowerLogicTests.swift
        MenuModelTests.run()    // tests/MenuModelTests.swift
        print("\(passes) passed, \(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }

    // Audit 2026-10-23 Medium: "is the rule already working?" must not be fooled by other sudo rules.
    static func sudoCheck() {
        let needsPassword = "sudo: a password is required\n"
        let notAllowed = "Sorry, user vinnie is not allowed to execute '/usr/bin/pmset -a disablesleep 1' as root on mac.\n"
        // No Wakey rule file, but another NOPASSWD rule let sudo run pmset, and pmset failed:
        // the old `sudo -n -l` check said "pmset itself failed" here. It must ask for the password.
        check(failureNeedsRule(ruleFileExists: false, sudoStderr: ""), "no rule file, silent failure -> install")
        check(failureNeedsRule(ruleFileExists: false, sudoStderr: needsPassword), "no rule file, password -> install")
        // Rule file there, but a later sudoers file overrides it: sudo still wants a password.
        check(failureNeedsRule(ruleFileExists: true, sudoStderr: needsPassword), "rule file, password -> install")
        check(failureNeedsRule(ruleFileExists: true, sudoStderr: notAllowed), "rule file, not allowed -> install")
        // Rule file there but sudo rejects it (wrong mode or owner, parse error): reinstall, as before PR #3.
        for bad in ["sudo: /etc/sudoers.d/sleeptoggle-vinnie is mode 0644, should be 0440\n",
                    "sudo: /etc/sudoers.d/sleeptoggle-vinnie is owned by uid 501, should be 0\n",
                    "sudo: parse error in /etc/sudoers.d/sleeptoggle-vinnie near line 1\nsudo: no valid sudoers sources found, quitting\nsudo: unable to initialize policy plugin\n",
                    ">>> /etc/sudoers.d/sleeptoggle-vinnie: syntax error near line 1 <<<\n"] {
            check(failureNeedsRule(ruleFileExists: true, sudoStderr: bad), "rule file rejected by sudo -> install: \(bad.prefix(50))")
        }
        // A sudo warning that still runs pmset is not a refusal.
        check(!failureNeedsRule(ruleFileExists: true, sudoStderr: "sudo: unable to resolve host mac: nodename nor servname provided\n"), "rule file, sudo warning, pmset failed -> pmset failed")
        // Rule file there and sudo ran pmset: the failure is pmset's own.
        check(!failureNeedsRule(ruleFileExists: true, sudoStderr: ""), "rule file, silent pmset failure -> pmset failed")
        check(!failureNeedsRule(ruleFileExists: true, sudoStderr: "pmset: Usage error\n"), "rule file, pmset error -> pmset failed")
        // Right after a successful install.
        check(resultAfterInstall(sudoStderr: needsPassword) == .ruleOverridden, "after install, password -> overridden")
        check(resultAfterInstall(sudoStderr: notAllowed) == .ruleOverridden, "after install, not allowed -> overridden")
        check(resultAfterInstall(sudoStderr: "") == .pmsetFailed, "after install, silent -> pmset failed")
        check(!sudoRefused("SleepDisabled\t\t1\n"), "pmset output is not a sudo refusal")
    }

    // Audit 2026-10-23 Low: a VoiceOver press after the password box or an alert must still switch.
    static func clicks() {
        func act(mouseUp: Bool = true, otherWindow: Bool = false, seen: Bool = false, right: Bool = false,
                 control: Bool = false, time: TimeInterval = 100, ignoreUntil: TimeInterval = 50) -> ClickAction {
            clickAction(mouseUp: mouseUp, otherWindow: otherWindow, seenBefore: seen, right: right,
                        control: control, time: time, ignoreUntil: ignoreUntil)
        }
        // Real clicks on the button.
        check(act() == .toggle, "fresh left click switches")
        check(act(right: true) == .menu, "fresh right click opens the menu")
        check(act(control: true) == .menu, "fresh Control-click opens the menu")
        check(act(time: 40) == .ignore, "click queued behind the password box is dropped")
        check(act(right: true, time: 40) == .menu, "queued right click still opens the menu (as before)")
        // VoiceOver presses: the current event is stale.
        check(act(seen: true, time: 40) == .toggle, "stale old click (seen before) -> VoiceOver press switches")
        check(act(seen: true, right: true) == .toggle, "stale right click -> switches, not the menu")
        check(act(mouseUp: false, time: 40) == .toggle, "stale Return key from the alert -> switches")
        check(act(mouseUp: false, control: true) == .toggle, "stale Control-key event -> switches, not the menu")
        check(act(otherWindow: true, time: 40) == .toggle, "stale click on the alert's OK button -> switches")
        check(act(mouseUp: false, time: 0) == .toggle, "no current event at all -> switches")
    }

    // Audit 2026-10-23 Low: switching to awake with the lid already shut applies Lights Off.
    static func switchWithLidShut() {
        check(lightsOffAfterSwitch(result: .done, nowAwake: true, lidShut: true), "awake on, lid shut -> lights off")
        check(!lightsOffAfterSwitch(result: .done, nowAwake: true, lidShut: false), "awake on, lid open -> nothing")
        check(!lightsOffAfterSwitch(result: .done, nowAwake: false, lidShut: true), "back to normal, lid shut -> nothing")
        check(!lightsOffAfterSwitch(result: .cancelled, nowAwake: true, lidShut: true), "password cancelled -> nothing")
        check(!lightsOffAfterSwitch(result: .pmsetFailed, nowAwake: true, lidShut: true), "switch failed -> nothing")
    }

    // Audit 2026-10-23 Low: less always-on work. Light levels are read every 5 s in normal mode.
    static func polling() {
        let normalReads = (1...60).filter { readLevelsNow(tick: $0, awake: false) }.count
        let awakeReads = (1...60).filter { readLevelsNow(tick: $0, awake: true) }.count
        check(normalReads == 12, "normal mode: 12 reads a minute (was 60), got \(normalReads)")
        check(awakeReads == 60, "awake mode: still every second, got \(awakeReads)")
    }

    // Audit 2026-10-23 Low: a screen dimmed before display sleep, or asleep, is not saved.
    static func dimmedScreen() {
        check(screenReadingUsable(idleSeconds: 0.5, displayAsleep: false), "in use -> kept")
        check(screenReadingUsable(idleSeconds: 29.9, displayAsleep: false), "idle under 30 s (reading, a video) -> kept")
        check(!screenReadingUsable(idleSeconds: 30, displayAsleep: false), "idle 30 s -> dropped")
        check(!screenReadingUsable(idleSeconds: 95, displayAsleep: false), "idle dim before display sleep -> dropped")
        check(!screenReadingUsable(idleSeconds: 1, displayAsleep: true), "display asleep -> dropped")
    }

    // Version 1.1: the menu's Quit switches back to normal sleep first, and warns if it couldn't.
    static func quitting() {
        check(quitTitle(awake: true) == "Quit and Allow Sleep Again", "orange: the Quit row says it allows sleep again")
        check(quitTitle(awake: false) == "Quit Wakey", "blue: plain Quit")
        check(!quitNeedsWarning(.done), "switched back -> quit, no warning")
        for r in [SwitchResult.cancelled, .failed, .pmsetFailed, .ruleOverridden] {
            check(quitNeedsWarning(r), "couldn't switch back (\(r)) -> warn before quitting")
        }
    }

    // Version 1.3: a version change leaves a copy of the old settings behind (Settings.registerDefaults).
    static func settingsBackups() {
        func step(_ v: String?, _ last: String?, id: Bool = true, saved: Int = 5) -> SettingsBackupStep {
            settingsBackupStep(appVersion: v, lastRunVersion: last, hasBundleID: id, savedCount: saved)
        }
        check(step("1.3", nil) == .backUpThenRecord, "first 1.3 launch after 1.2 (no lastRunVersion) -> back up")
        check(step("1.4", "1.3") == .backUpThenRecord, "upgrade -> back up")
        check(step("1.3", "1.4") == .backUpThenRecord, "downgrade -> back up too")
        check(step("1.3", "1.3") == .nothing, "same version -> nothing")
        check(step("1.3", nil, saved: 0) == .recordVersion, "brand-new install -> nothing to back up, still record")
        check(step("1.3", nil, id: false) == .nothing, "no bundle ID (tests, tools) -> nothing, not even a record")
        check(step(nil, nil) == .nothing, "no version (not an app bundle) -> nothing")
        check(step("", "1.2") == .nothing, "empty version -> nothing")

        let when = Date(timeIntervalSince1970: 1_797_626_523)   // 2026-12-18 20:42:03 UTC
        let name = settingsBackupName(date: when, newVersion: "1.3")
        check(name == "settings-20261218-204203Z-before-1.3.plist", "backup name, got \(name)")
        check(isSettingsBackupName(name), "the backup name is recognized as one")
        let padded = settingsBackupName(date: Date(timeIntervalSince1970: 1_767_323_045), newVersion: "1.3")   // 2026-01-02 03:04:05 UTC
        check(padded == "settings-20260102-030405Z-before-1.3.plist", "backup name pads with zeros, got \(padded)")
        let odd = settingsBackupName(date: when, newVersion: "1.3/../x y")
        check(!odd.contains("/") && !odd.contains(" ") && isSettingsBackupName(odd), "odd version can't make a path, got \(odd)")

        for other in ["com.vinnie.wakey.plist", "settings.plist", "notes.txt", ".DS_Store",
                      "settings-2026121-204203Z-before-1.3.plist", "settings-20261218-204203-before-1.3.plist",
                      "settings-20261218-204203Z-before-.plist", "settings-20261218-204203Z-before-1.3.plist.bak",
                      "settings-20261218-204203Z-before-1.3 copy.plist", "settings-2026121x-204203Z-before-1.3.plist",
                      "Settings-20261218-204203Z-before-1.3.plist"] {
            check(!isSettingsBackupName(other), "not a backup name: \(other)")
        }

        // 12 backups, one a day, plus files that aren't ours: the 2 oldest go, nothing else.
        let day = 86_400.0
        let backups = (0..<12).map { settingsBackupName(date: when.addingTimeInterval(Double($0) * day), newVersion: "1.\($0)") }
        let folder = ["notes.txt", "settings.plist", ".DS_Store"] + backups.shuffled()
        let gone = settingsBackupsToDelete(folder)
        check(Set(gone) == Set(backups[0..<2]), "12 backups -> the 2 oldest are deleted, got \(gone)")
        check(settingsBackupsToDelete(Array(backups[0..<10]) + ["notes.txt"]).isEmpty, "10 backups -> nothing deleted")
        check(settingsBackupsToDelete([]).isEmpty, "empty folder -> nothing deleted")
        // The one just written is kept even when its time is the oldest (the clock was wrong).
        let old = settingsBackupName(date: Date(timeIntervalSince1970: 0), newVersion: "1.3")
        let goneOld = settingsBackupsToDelete(Array(backups[0..<10]) + [old], justWritten: old)
        check(!goneOld.contains(old) && goneOld == [backups[0]], "the backup just written is never deleted, got \(goneOld)")
        check(settingsBackupsToDelete(backups, justWritten: backups[11]).count == 2, "just written newest -> still 10 kept")
    }
}
