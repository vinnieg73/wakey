// Lights Off When Lid Closes: watching the lid, turning the lights off, and bringing them back.
import AppKit

extension AppDelegate {
    func checkLid() {
        let closed = lidClosed()
        lidTick += 1
        if closed, lightsAreOff, lightsOffOnLid, (keyboard.level ?? 0) > 0 { keyboard.set(0) }  // auto-brightness can relight it
        if !closed, settling > 0 || readLevelsNow(tick: lidTick, awake: awake) { remember() }   // every 5 s in normal mode; settling counts seconds
        guard closed != lidWasClosed else { return }
        lidWasClosed = closed
        if closed { recent.dropLast().forEach { save($0) } }  // keep older readings; the newest may be close-time dimming
        recent.removeAll()
        settling = 3
        if closed {
            lightsOff()
        } else if lightsAreOff {
            restoreLights()
        }
    }

    /// Lid is shut: keyboard light off, and the screen off unless an external display is attached.
    func lightsOff() {
        // Only while staying awake: in normal mode the Mac just goes to sleep.
        guard lightsOffOnLid, !lightsAreOff, sleepDisabled() else { return }
        lightsAreOff = true
        keyboard.set(0)
        // With an external display attached, the lid closing is just clamshell mode: leave screens on.
        let external = NSScreen.screens.contains {
            guard let n = $0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return false }
            return CGDisplayIsBuiltin(n.uint32Value) == 0
        }
        if !external { displaysOffNow() }
    }

    /// Saves the keyboard and screen levels from 3 readings ago (3 s in awake mode, 15 s in normal mode),
    /// so dimming while the lid is closing (or just after it opens) never gets saved as the level to come back to.
    func remember() {
        if settling > 0 { settling -= 1; return }
        // A screen dimmed before display sleep (or asleep) must not become the level to come back to.
        let screenOK = screenReadingUsable(idleSeconds: userIdleSeconds(), displayAsleep: ScreenLight.isAsleep)
        recent.append((keyboard.level, screenOK ? ScreenLight.level : nil))
        guard recent.count > 3 else { return }
        save(recent.removeFirst())
    }

    /// Saves one reading. Keyboard 0 (idle-off), a screen reading of 0 (display off) and a missing
    /// reading (nil, also used for a screen dimmed or asleep) are skipped.
    func save(_ r: (keyboard: Float?, screen: Float?)) {
        if let k = r.keyboard, k > 0.02 { UserDefaults.standard.set(k, forKey: "lastKeyboardLevel") }
        if let s = r.screen, s > 0.001 { UserDefaults.standard.set(s, forKey: "lastScreenLevel") }
    }

    /// Puts the keyboard and screen back to their last lid-open levels. Applied a few times,
    /// since macOS sets its own levels for a moment after the lid opens.
    func restoreLights() {
        lightsAreOff = false
        let d = UserDefaults.standard
        let k = d.object(forKey: "lastKeyboardLevel") == nil ? nil : d.float(forKey: "lastKeyboardLevel")
        let s = d.object(forKey: "lastScreenLevel") == nil ? nil : d.float(forKey: "lastScreenLevel")
        let apply = { [weak self] in
            if let k { self?.keyboard.set(k) }
            if let s { ScreenLight.set(s) }
        }
        apply()
        for delay in [0.3, 1, 2.5] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                if self?.lidWasClosed == false { apply() }
            }
        }
    }
}
