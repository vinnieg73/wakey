// Wakey's saved settings, all in one place (UserDefaults, com.vinnie.wakey).
// The key names and value types below never change: older versions of Wakey read the same keys.
// New settings get new keys.
import Foundation

enum Settings {
    private static let d = UserDefaults.standard

    /// Defaults for keys nothing has saved yet. Called once at launch, before anything is read.
    static func registerDefaults() {
        d.register(defaults: ["lightsOffOnLid": true, "sleepOnLowBattery": true])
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
}
