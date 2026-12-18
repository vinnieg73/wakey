// The app: the menu bar button, launch, clicks, switching and quitting.
// The menu lives in AppDelegate+Menu.swift, Lights Off When Lid Closes in AppDelegate+Lights.swift.
import AppKit
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    let menu = NSMenu()
    let stateRow = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    let toggleRow = NSMenuItem(title: "", action: #selector(toggle), keyEquivalent: "")
    let loginRow = NSMenuItem(title: "Open at Login", action: #selector(toggleLogin), keyEquivalent: "")
    let lightsRow = NSMenuItem(title: "Lights Off When Lid Closes", action: #selector(toggleLights), keyEquivalent: "")
    let batteryRow = NSMenuItem(title: "Allow Sleep on Low Battery", action: #selector(toggleLowBattery), keyEquivalent: "")
    let helpRow = NSMenuItem(title: "Wakey Help", action: #selector(showHelp), keyEquivalent: "")
    let quitRow = NSMenuItem(title: "Quit Wakey", action: #selector(quitFromMenu), keyEquivalent: "q")
    var activity: NSObjectProtocol?   // App Nap opt-out token
    var awake = false
    var busy = false                  // a switch is in progress
    var ignoreClicksUntil: TimeInterval = 0   // clicks queued before this time (system uptime) are dropped
    var lastClickEvent: (type: NSEvent.EventType, time: TimeInterval)?   // the event the button's last press saw
    var ticks = 0                     // counts the once-a-second ticks, for the slower checks
    var lowBatteryArmed = true        // the low-battery rule may still act (see lowBatteryCheck in PowerLogic.swift)
    var lowBatteryLogged = false      // a failed low-battery switch was logged (once, not every 30 s)

    let keyboard = KeyboardLight()
    var lidWasClosed = false
    var lightsAreOff = false {        // set while we have the keyboard light off; saved so a crash can't strand it
        didSet { Settings.lightsOffByWakey = lightsAreOff }
    }
    var recent: [(keyboard: Float?, screen: Float?)] = []   // last few readings while the lid is open
    var settling = 0                  // readings to skip right after the lid opens
    var lidTick = 0                   // counts lid checks, for the slower level reads in normal mode
    var lightsOffOnLid: Bool {
        get { Settings.lightsOffOnLid }
        set { Settings.lightsOffOnLid = newValue }
    }

    func applicationDidFinishLaunching(_ n: Notification) {
        Settings.registerDefaults()   // before anything reads a setting
        buildMenu()

        item.button?.target = self
        item.button?.action = #selector(clicked)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        // VoiceOver and keyboard users: pressing the button switches, this action opens the menu.
        item.button?.setAccessibilityCustomActions([
            NSAccessibilityCustomAction(name: "Show menu") { [weak self] in
                DispatchQueue.main.async { self?.showMenu() }   // after the accessibility call returns
                return true
            }
        ])

        // Start at login by default; after the first launch the menu checkmark decides.
        // Only from /Applications (not the build folder copy), and only marked done if it worked.
        if !Settings.didSetupLogin, Bundle.main.bundlePath.hasPrefix("/Applications/") {
            do {
                try SMAppService.mainApp.register()
                Settings.didSetupLogin = true
            } catch {
                NSLog("Wakey: login item register failed: %@", error.localizedDescription)  // tries again next launch
            }
        }

        refresh()
        checkBattery()   // the low-battery rule: now, then about every 30 s (see tick())

        // Watch the lid. Starting with the lid already shut doesn't count as closing it.
        lidWasClosed = lidClosed()
        if Settings.lightsOffByWakey {
            // Wakey died with the lights off: bring them back now, or keep them off until the lid opens.
            if lidWasClosed { lightsAreOff = true } else { restoreLights() }
        } else if !lidWasClosed, Settings.lastKeyboardLevel == nil || Settings.lastScreenLevel == nil {
            // Nothing saved yet (first launch): save what we see now.
            save((keyboard.level, ScreenLight.level))
        }
        // The one timer: the lid, the sleep state and the battery (see tick()).
        let t1 = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.tick() }
        t1.tolerance = 0.2
        RunLoop.main.add(t1, forMode: .common)   // .common: keeps running while the menu is open
        // Stops App Nap from delaying the lid checks (the token must stay alive).
        activity = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "Watching the lid")
    }

    /// Once a second: the lid, then the sleep state, then every 30 s the low-battery rule.
    /// The sleep state comes from IOKit (nearly free), so a change made elsewhere (Terminal) shows within
    /// a second. Without that value it falls back to running pmset every 15 s, as before.
    func tick() {
        checkLid()
        ticks += 1
        if refreshStateNow(tick: ticks, seen: sleepDisabledFromIOKit(), awake: awake) { refreshState() }
        if ticks % lowBatteryCheckEvery == 0 { checkBattery() }
    }

    // Opening the app again brings back a hidden menu bar icon.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        item.isVisible = true
        return true
    }

    func applicationWillTerminate(_ n: Notification) {
        // With the lid shut, leave the saved flag so the next launch restores the lights.
        if lightsAreOff, !lidClosed() { restoreLights() }
    }

    func menuDidClose(_ m: NSMenu) { item.menu = nil }

    @objc func clicked() {
        // A VoiceOver press has no event of its own: currentEvent is whatever the app handled last
        // (an old click, the Return that closed an alert). Only a new mouse-up on the button is a click.
        let e = NSApp.currentEvent
        let seen = e.map { lastClickEvent?.type == $0.type && lastClickEvent?.time == $0.timestamp } ?? false
        if let e { lastClickEvent = (e.type, e.timestamp) }
        let action = clickAction(
            mouseUp: e?.type == .leftMouseUp || e?.type == .rightMouseUp,
            otherWindow: (e?.windowNumber ?? 0) != 0 && e?.windowNumber != item.button?.window?.windowNumber,   // the number outlives a freed alert
            seenBefore: seen,
            right: e?.type == .rightMouseUp,
            control: e?.modifierFlags.contains(.control) == true,
            time: e?.timestamp ?? 0,
            ignoreUntil: ignoreClicksUntil)   // clicks queued during the password box or the alert are dropped
        switch action {
        case .menu: showMenu()
        case .toggle: toggle()
        case .ignore: break
        }
    }

    /// The menu's Quit. While awake mode is on it switches back to normal sleep first: quitting would
    /// otherwise leave the Mac unable to sleep, with no icon left to switch it back. A restart, a logout
    /// and `quit app "Wakey"` (the install steps) don't come through here, so they keep the setting.
    @objc func quitFromMenu() {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        if sleepDisabled() {
            let result = setSleepDisabled(false)
            if result == .done { switchedByHand(nowAwake: false) }
            if quitNeedsWarning(result) {
                NSApp.activate(ignoringOtherApps: true)
                let a = NSAlert()
                a.messageText = "Wakey couldn't switch sleep back on"
                a.informativeText = "If you quit now, the Mac stays awake with the lid closed, and there's no icon to switch it back."
                a.addButton(withTitle: "Don't Quit")
                a.addButton(withTitle: "Quit Anyway")
                let stay = a.runModal() == .alertFirstButtonReturn
                ignoreClicksUntil = ProcessInfo.processInfo.systemUptime
                if stay { refresh(); return }
            }
        }
        NSApp.terminate(nil)
    }

    @objc func toggle() {
        guard !busy else { return }
        busy = true
        defer { busy = false }   // stays set while the alert is open, so clicks during it can't start another switch
        let on = !sleepDisabled()   // read the real state, not the cached one
        let result = setSleepDisabled(on)
        if askedForPassword { ignoreClicksUntil = ProcessInfo.processInfo.systemUptime }
        if result == .done { switchedByHand(nowAwake: on) }
        if result == .failed || result == .pmsetFailed || result == .ruleOverridden {   // cancelling the password prompt stays silent and leaves it unchanged
            NSApp.activate(ignoringOtherApps: true)
            let a = NSAlert()
            a.messageText = "Wakey couldn't switch sleep"
            switch result {
            case .pmsetFailed:
                a.informativeText = "The permission is set up, but pmset itself failed. Try again, or run \"pmset -g\" in Terminal to check."
            case .ruleOverridden:
                a.informativeText = "Wakey's permission is installed, but another sudo rule on this Mac overrides it. Check the other files in /etc/sudoers.d."
            default:
                a.informativeText = "Switching needs an administrator account, and its password once, the first time."
            }
            a.runModal()
            ignoreClicksUntil = ProcessInfo.processInfo.systemUptime
        }
        if lightsOffAfterSwitch(result: result, nowAwake: on, lidShut: lidClosed()) { lightsOff() }
        refresh()
    }

    /// After a switch made by a click or the menu that worked: the low-battery note is cleared, and switching
    /// awake mode on while the battery is already low keeps the low-battery rule from undoing it.
    func switchedByHand(nowAwake: Bool) {
        Settings.lowBatterySwitchAt = nil
        lowBatteryArmed = armedAfterManualSwitch(nowAwake: nowAwake, battery: batteryStatus(), armed: lowBatteryArmed)
    }
}
