// Low battery: on battery and nearly empty, switch back to normal sleep, so a Mac in a bag with the lid
// shut doesn't run until it's flat. The rule itself is lowBatteryCheck() in PowerLogic.swift.
import AppKit

extension AppDelegate {
    /// Runs at launch and about every 30 s. In the background, maybe with the lid shut: it only uses the
    /// no-password rule (never the password box) and never shows an alert. The lights are left to the lid code.
    func checkBattery() {
        let settingOn = Settings.sleepOnLowBattery
        guard lowBatteryNeedsCheck(awake: awake, settingOn: settingOn, armed: lowBatteryArmed) else { return }
        let rule = lowBatteryCheck(awake: awake, battery: batteryStatus(), settingOn: settingOn, armed: lowBatteryArmed)
        guard rule.switchBack else {
            lowBatteryArmed = rule.armed
            lowBatteryLogged = false
            return
        }
        guard sleepDisabled() else { refreshState(); return }   // the face was behind: already normal sleep
        let r = sudoPmset(false)
        guard r.ok else {
            // Keep everything as it is: the next check tries again. Logged once, not every 30 s.
            if !lowBatteryLogged {
                NSLog("Wakey: low battery, couldn't switch back to normal sleep: %@",
                      r.err.trimmingCharacters(in: .whitespacesAndNewlines) as NSString)
                lowBatteryLogged = true
            }
            return
        }
        lowBatteryArmed = rule.armed
        lowBatteryLogged = false
        Settings.lowBatterySwitchAt = Date()
        refresh()
    }
}
