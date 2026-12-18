// Wakey's saved settings, all in one place (UserDefaults, com.vinnie.wakey).
// The key names and value types below never change: older versions of Wakey read the same keys.
// New settings get new keys. A change of format needs a migration and a backup first.
//
// Every saved key, its type, and the version it arrived in ("1.0" = the unnumbered builds before 1.1).
// This list is the record future versions migrate from: add new keys at the bottom.
//   lightsOffOnLid      Bool    1.0   default true (registered, not saved until changed)
//   lightsOffByWakey    Bool    1.0
//   lastKeyboardLevel   Float   1.0   0...1, missing = nothing saved yet
//   lastScreenLevel     Float   1.0   0...1, missing = nothing saved yet
//   didSetupLogin       Bool    1.0
//   sleepOnLowBattery   Bool    1.3   default true (registered, not saved until changed)
//   awakeSince          Date    1.3   missing while in normal sleep
//   lowBatterySwitchAt  Date    1.3   missing until the low-battery rule switches
//   lastRunVersion      String  1.3   the version that last launched (for the backups below)
//
// Backups: when the version changes, the old settings are copied to
// ~/Library/Application Support/Wakey/Backups/settings-<time>-before-<version>.plist (the newest 10 are kept).
import Foundation

enum Settings {
    private static let d = UserDefaults.standard

    /// Defaults for keys nothing has saved yet. Called once at launch, before anything is read.
    /// It first backs up the old settings if this is a new version, before anything writes.
    static func registerDefaults() {
        backUpIfNewVersion()
        d.register(defaults: ["lightsOffOnLid": true, "sleepOnLowBattery": true])
    }

    /// A new version (or the first 1.3 launch) leaves a copy of the old settings in the Backups folder, then
    /// records the version. Never stops the launch: if the backup fails it logs, records nothing, and tries
    /// again at the next launch. The tests and tools have no bundle ID, so they skip all of this.
    private static func backUpIfNewVersion() {
        let id = Bundle.main.bundleIdentifier
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        // What is saved right now, from UserDefaults itself (the file on disk can lag behind).
        let saved = id.flatMap { d.persistentDomain(forName: $0) } ?? [:]
        let step = settingsBackupStep(appVersion: version, lastRunVersion: lastRunVersion,
                                      hasBundleID: id != nil, savedCount: saved.count)
        guard step != .nothing, let version else { return }
        if step == .backUpThenRecord {
            do {
                try writeBackup(saved, newVersion: version)
            } catch {
                NSLog("Wakey: settings backup failed, will try again next launch: %@", error.localizedDescription)
                return
            }
        }
        lastRunVersion = version
    }

    /// Writes `saved` as an XML plist into ~/Library/Application Support/Wakey/Backups, then deletes all
    /// but the newest backups. Throws only if the backup itself could not be written.
    private static func writeBackup(_ saved: [String: Any], newVersion: String) throws {
        let fm = FileManager.default
        let support = try fm.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        let folder = support.appending(path: "Wakey/Backups", directoryHint: .isDirectory)
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        let data = try PropertyListSerialization.data(fromPropertyList: saved, format: .xml, options: 0)
        let name = settingsBackupName(date: Date(), newVersion: newVersion)
        try data.write(to: folder.appending(path: name, directoryHint: .notDirectory), options: .atomic)
        // The backup is safe now. A failed clean-up is only logged: it must not cause a new backup every launch.
        do {
            let names = try fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil).map { $0.lastPathComponent }
            for old in settingsBackupsToDelete(names, justWritten: name) {
                try fm.removeItem(at: folder.appending(path: old, directoryHint: .notDirectory))
            }
        } catch {
            NSLog("Wakey: couldn't delete old settings backups: %@", error.localizedDescription)
        }
    }

    /// The menu's "Lights Off When Lid Closes" tick.
    static var lightsOffOnLid: Bool {
        get { d.bool(forKey: "lightsOffOnLid") }
        set { d.set(newValue, forKey: "lightsOffOnLid") }
    }

    /// True while Wakey has the lights off. Saved so that a crash can't leave them off for good.
    static var lightsOffByWakey: Bool {
        get { d.bool(forKey: "lightsOffByWakey") }
        set { d.set(newValue, forKey: "lightsOffByWakey") }
    }

    /// The keyboard light level to come back to (0...1). nil: nothing saved yet.
    static var lastKeyboardLevel: Float? {
        get { d.object(forKey: "lastKeyboardLevel") == nil ? nil : d.float(forKey: "lastKeyboardLevel") }
        set { if let v = newValue { d.set(v, forKey: "lastKeyboardLevel") } else { d.removeObject(forKey: "lastKeyboardLevel") } }
    }

    /// The screen brightness to come back to (0...1). nil: nothing saved yet.
    static var lastScreenLevel: Float? {
        get { d.object(forKey: "lastScreenLevel") == nil ? nil : d.float(forKey: "lastScreenLevel") }
        set { if let v = newValue { d.set(v, forKey: "lastScreenLevel") } else { d.removeObject(forKey: "lastScreenLevel") } }
    }

    /// True once Open at Login was set up (or the user chose), so a launch doesn't turn it back on.
    static var didSetupLogin: Bool {
        get { d.bool(forKey: "didSetupLogin") }
        set { d.set(newValue, forKey: "didSetupLogin") }
    }

    // ---- New in Version 1.3 ----

    /// The menu's low-battery tick: on battery and nearly empty, switch back to normal sleep. On by default.
    static var sleepOnLowBattery: Bool {
        get { d.bool(forKey: "sleepOnLowBattery") }
        set { d.set(newValue, forKey: "sleepOnLowBattery") }
    }

    /// When awake mode was last seen going on. nil while in normal sleep.
    static var awakeSince: Date? {
        get { d.object(forKey: "awakeSince") as? Date }
        set { if let v = newValue { d.set(v, forKey: "awakeSince") } else { d.removeObject(forKey: "awakeSince") } }
    }

    /// When the low-battery rule last switched back to normal sleep. Cleared at the next switch.
    static var lowBatterySwitchAt: Date? {
        get { d.object(forKey: "lowBatterySwitchAt") as? Date }
        set { if let v = newValue { d.set(v, forKey: "lowBatterySwitchAt") } else { d.removeObject(forKey: "lowBatterySwitchAt") } }
    }

    /// The version that last launched ("1.3"). nil before Version 1.3. Only the backup above uses it.
    static var lastRunVersion: String? {
        get { d.string(forKey: "lastRunVersion") }
        set { if let v = newValue { d.set(v, forKey: "lastRunVersion") } else { d.removeObject(forKey: "lastRunVersion") } }
    }
}
