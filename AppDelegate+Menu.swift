// The right-click menu: its rows, their titles, and what each row does.
import AppKit
import ServiceManagement

extension AppDelegate {
    /// Puts the rows into the menu. Called once at launch.
    func buildMenu() {
        stateRow.isEnabled = false
        toggleRow.target = self
        loginRow.target = self
        lightsRow.target = self
        helpRow.target = self
        quitRow.target = self
        menu.addItem(stateRow)
        menu.addItem(toggleRow)
        menu.addItem(.separator())
        menu.addItem(lightsRow)
        menu.addItem(loginRow)
        menu.addItem(.separator())
        menu.addItem(helpRow)
        menu.addItem(quitRow)
        menu.delegate = self
    }

    /// Everything, including the login item status (an XPC call), for the menu and after changes.
    func refresh() {
        refreshState()
        let login = SMAppService.mainApp.status
        loginRow.title = login == .requiresApproval ? "Open at Login (needs approval)" : "Open at Login"
        loginRow.state = login == .enabled ? .on : login == .requiresApproval ? .mixed : .off
    }

    /// The sleep state, the icon and the menu titles. The timer runs only this part.
    func refreshState() {
        awake = sleepDisabled()
        let label = awake ? "Staying awake with lid closed" : "Normal sleep"
        let img = awake ? awakeIcon : sleepIcon
        img.isTemplate = false
        img.accessibilityDescription = label
        item.button?.image = img
        item.button?.toolTip = "\(label)\nClick to switch"
        stateRow.title = awake ? "Awake: lid can close" : "Normal sleep"
        toggleRow.title = awake ? "Allow Sleep Again" : "Keep Awake with Lid Closed"
        quitRow.title = quitTitle(awake: awake)
        lightsRow.state = lightsOffOnLid ? .on : .off
    }

    func showMenu() {
        refresh()
        item.menu = menu
        item.button?.performClick(nil)
    }

    @objc func toggleLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled {
                try service.unregister()
                UserDefaults.standard.set(true, forKey: "didSetupLogin")   // the user chose; launch won't override it
            } else if service.status == .requiresApproval {
                // Handled below: opens System Settings.
            } else if !Bundle.main.bundlePath.hasPrefix("/Applications/") {
                // A build-folder copy would register a path the next build deletes.
                NSApp.activate(ignoringOtherApps: true)
                let alert = NSAlert()
                alert.messageText = "Open at Login works only from Applications"
                alert.informativeText = "Copy Wakey to /Applications and open it from there, then turn this on."
                alert.runModal()
            } else {
                try service.register()
                UserDefaults.standard.set(true, forKey: "didSetupLogin")
            }
        } catch {
            NSApp.activate(ignoringOtherApps: true)
            let alert = NSAlert()
            alert.messageText = "Couldn't change Open at Login"
            alert.informativeText = error.localizedDescription
            alert.runModal()
        }
        // Needs the user's OK in System Settings.
        if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        refresh()
    }

    @objc func toggleLights() {
        lightsOffOnLid.toggle()
        // Ticked with the lid already shut: act now. Unticked: checkLid stops holding the light at 0,
        // and it comes back as usual when the lid opens.
        if lightsOffOnLid, lidWasClosed { lightsOff() }
        refresh()
    }

    @objc func showHelp() {
        guard !busy else { return }
        busy = true
        defer { busy = false }   // as with the other alerts: no switching while it's open
        NSApp.activate(ignoringOtherApps: true)
        makeHelpAlert().runModal()
        ignoreClicksUntil = ProcessInfo.processInfo.systemUptime
    }
}
