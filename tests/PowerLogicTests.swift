// Checks for PowerLogic.swift. Run with tests/run.sh (LogicTests.main calls run()).
import Foundation

enum PowerLogicTests {
    static func run() {
        stateTick()
        lowBattery()
        manualSwitch()
    }

    static func check(_ ok: Bool, _ name: String) { LogicTests.check(ok, name) }

    // Version 1.3: the sleep state comes from IOKit once a second; pmset only when that value is missing.
    static func stateTick() {
        check(refreshStateNow(tick: 7, seen: true, awake: false), "IOKit says awake, face says asleep -> refresh now")
        check(refreshStateNow(tick: 7, seen: false, awake: true), "IOKit says asleep, face says awake -> refresh now")
        check(!refreshStateNow(tick: 7, seen: true, awake: true), "IOKit unchanged -> nothing")
        let unchanged = (1...120).filter { refreshStateNow(tick: $0, seen: false, awake: false) }.count
        check(unchanged == 2, "IOKit unchanged: refresh once a minute anyway, got \(unchanged) in 2 min")
        let fallback = (1...60).filter { refreshStateNow(tick: $0, seen: nil, awake: false) }.count
        check(fallback == 4, "no IOKit value: pmset every 15 s, got \(fallback) a minute")
        check(!refreshStateNow(tick: 7, seen: nil, awake: true), "no IOKit value, off the 15 s beat -> nothing")
    }

    // Version 1.3: low battery switches back to normal sleep once, then waits for the next charge.
    static func lowBattery() {
        let low: BatteryStatus = (onBattery: true, percent: 10)
        func rule(awake: Bool = true, battery: BatteryStatus? = low, settingOn: Bool = true, armed: Bool = true) -> (switchBack: Bool, armed: Bool) {
            lowBatteryCheck(awake: awake, battery: battery, settingOn: settingOn, armed: armed)
        }
        check(lowBatteryPercent == 10, "threshold is 10%")
        // Acts.
        let acted = rule()
        check(acted.switchBack && !acted.armed, "awake, on battery, at 10%, setting on, armed -> switch back, disarm")
        check(rule(battery: (true, 3)).switchBack, "at 3% -> switch back")
        // Doesn't act.
        check(!rule(battery: (true, 11)).switchBack, "11% -> nothing")
        check(!rule(battery: (false, 5)).switchBack, "on the charger at 5% -> nothing")
        check(!rule(battery: nil).switchBack, "no battery (desktop Mac) -> nothing")
        check(!rule(awake: false).switchBack, "normal sleep already -> nothing")
        check(!rule(settingOn: false).switchBack, "setting off -> nothing")
        check(!rule(armed: false).switchBack, "already acted (disarmed) -> nothing")
        // Armed state.
        check(rule(armed: false).armed == false, "still low -> stays disarmed")
        check(rule(battery: (false, 5), armed: false).armed, "back on the charger -> armed again")
        check(rule(battery: (true, 11), armed: false).armed, "above 10% -> armed again")
        check(rule(battery: nil, armed: false).armed, "no battery -> armed")
        check(rule(awake: false).armed && rule(settingOn: false).armed, "low but not acting -> stays armed")
        // The full story: acts at 9%, Vinnie switches back on by hand at 8%, then charges, then runs down.
        var armed = true
        var r = rule(battery: (true, 9), armed: armed); armed = r.armed
        check(r.switchBack, "story: 9% -> switches back")
        armed = armedAfterManualSwitch(nowAwake: true, battery: (true, 8), armed: armed)
        r = rule(battery: (true, 8), armed: armed); armed = r.armed
        check(!r.switchBack, "story: switched on by hand at 8% -> left alone")
        r = rule(battery: (true, 5), armed: armed); armed = r.armed
        check(!r.switchBack, "story: still left alone at 5%")
        r = rule(battery: (false, 5), armed: armed); armed = r.armed
        check(armed, "story: on the charger -> armed again")
        r = rule(battery: (true, 10), armed: armed); armed = r.armed
        check(r.switchBack, "story: unplugged and down to 10% again -> switches back again")
        // Skipping the battery read never changes the outcome.
        var skipOK = true
        let batteries: [BatteryStatus?] = [nil, (true, 5), (true, 50), (false, 5)]
        for a in [false, true] {
            for s in [false, true] {
                for arm in [false, true] where !lowBatteryNeedsCheck(awake: a, settingOn: s, armed: arm) {
                    for b in batteries {
                        let x = lowBatteryCheck(awake: a, battery: b, settingOn: s, armed: arm)
                        if x.switchBack || x.armed != arm { skipOK = false }
                    }
                }
            }
        }
        check(skipOK, "no check needed -> the rule could not have changed anything")
        check(lowBatteryNeedsCheck(awake: true, settingOn: true, armed: true), "awake, setting on -> check")
        check(lowBatteryNeedsCheck(awake: false, settingOn: false, armed: false), "disarmed -> check (to re-arm)")
        check(!lowBatteryNeedsCheck(awake: false, settingOn: true, armed: true), "normal sleep, armed -> no battery read")
    }

    // Version 1.3: a switch made by hand. Switching awake on while low wins until the next charge.
    static func manualSwitch() {
        check(!armedAfterManualSwitch(nowAwake: true, battery: (true, 8), armed: true), "awake on by hand at 8% -> disarmed")
        check(armedAfterManualSwitch(nowAwake: true, battery: (true, 50), armed: false), "awake on by hand at 50% -> armed")
        check(armedAfterManualSwitch(nowAwake: true, battery: (false, 5), armed: false), "awake on by hand on the charger -> armed")
        check(armedAfterManualSwitch(nowAwake: true, battery: nil, armed: false), "no battery -> armed")
        check(!armedAfterManualSwitch(nowAwake: false, battery: (true, 8), armed: false), "normal sleep by hand while low -> unchanged (disarmed)")
        check(armedAfterManualSwitch(nowAwake: false, battery: (true, 8), armed: true), "normal sleep by hand while low -> unchanged (armed)")
    }
}
