// Decision rules for the power side of Wakey (the sleep state check and the low-battery rule), kept free of
// AppKit and IOKit so tests/run.sh can build and check them on their own.
import Foundation

// ---- The sleep state, checked on the once-a-second tick ----

/// Without the IOKit value, `pmset -g` is run every this many seconds (as before Version 1.3).
let pmsetPollEvery = 15

/// With the IOKit value, everything is refreshed at least this often anyway (seconds),
/// so words that change with time (how long awake mode has been on) stay current.
let stateRefreshEvery = 60

/// Whether this tick (one a second, counted by `tick`) refreshes the sleep state: the face and the menu titles.
/// `seen`: SleepDisabled as read from IOKit this second, nil when that value isn't there.
func refreshStateNow(tick: Int, seen: Bool?, awake: Bool) -> Bool {
    guard let seen = seen else { return tick % pmsetPollEvery == 0 }   // no IOKit value: pmset every 15 s
    return seen != awake || tick % stateRefreshEvery == 0             // changed elsewhere (Terminal): now
}

// ---- Low battery: switch back to normal sleep before the battery runs out ----

/// On battery and at or below this charge (percent), Wakey switches back to normal sleep by itself.
let lowBatteryPercent = 10

/// The low-battery rule is checked every this many seconds (ticks), not every second.
let lowBatteryCheckEvery = 30

/// The internal battery: running on it or not, and its charge in percent.
typealias BatteryStatus = (onBattery: Bool, percent: Int)

/// True when running on the battery at or below `lowBatteryPercent`. No battery (nil) is never low.
func batteryIsLow(_ battery: BatteryStatus?) -> Bool {
    guard let b = battery else { return false }
    return b.onBattery && b.percent <= lowBatteryPercent
}

/// One check of the low-battery rule. `armed`: the rule may still act. It is disarmed once it acts, or when
/// awake mode is switched on by hand while low, and armed again on the charger or above the threshold.
/// Returns whether to switch back to normal sleep now, and the new armed state (keep the old one if the
/// switch fails, so the next check tries again).
func lowBatteryCheck(awake: Bool, battery: BatteryStatus?, settingOn: Bool, armed: Bool) -> (switchBack: Bool, armed: Bool) {
    guard batteryIsLow(battery) else { return (false, true) }       // charger, above 10%, or no battery: armed
    if armed, awake, settingOn { return (true, false) }             // acts once, then waits for the next charge
    return (false, armed)
}

/// Whether a check is needed at all. When this is false, `lowBatteryCheck` could not change anything
/// (it is armed, and awake mode or the setting is off), so the battery isn't even read.
func lowBatteryNeedsCheck(awake: Bool, settingOn: Bool, armed: Bool) -> Bool {
    (awake && settingOn) || !armed
}

/// The armed state after a switch made by hand (a click or the menu) that worked. Switching awake mode on
/// while the battery is already low disarms the rule: that choice wins until the next charge.
func armedAfterManualSwitch(nowAwake: Bool, battery: BatteryStatus?, armed: Bool) -> Bool {
    guard batteryIsLow(battery) else { return true }
    return nowAwake ? false : armed
}
