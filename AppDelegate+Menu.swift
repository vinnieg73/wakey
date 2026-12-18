// The right-click menu: its rows, their titles, and what each row does.
// The words (titles, the state line, tooltips) and the symbol names come from MenuModel.swift.
import AppKit
import ServiceManagement

/// A row's small gray symbol: a template image, so the menu tints it like the text (dimmed on the state row).
/// nil when this macOS doesn't have the symbol: the row then just has no image.
/// On macOS 27 and later the image only shows because buildMenu() asks for it (preferredImageVisibility).
private func rowImage(_ row: MenuRow) -> NSImage? {
    guard let plain = NSImage(systemSymbolName: menuSymbol(row), accessibilityDescription: nil) else { return nil }
    // The same size on every row, matched to the menu's text.
    let size = NSImage.SymbolConfiguration(pointSize: NSFont.menuFont(ofSize: 0).pointSize, weight: .regular, scale: .small)
    let symbol = plain.withSymbolConfiguration(size) ?? plain
    // The symbols have different widths (11 to 18 pt). Each one is centered in the same box, so the titles
    // start at the same place on every row, on every macOS version.
    let s = symbol.size
    let image = NSImage(size: rowImageBox, flipped: false) { rect in
        let fit = min(1, rect.width / max(s.width, 1), rect.height / max(s.height, 1))
        let w = s.width * fit, h = s.height * fit
        // Whole points, so the symbol stays sharp on a non-Retina screen (half a point there is a blurred pixel).
        symbol.draw(in: NSRect(x: (rect.midX - w / 2).rounded(.down), y: (rect.midY - h / 2).rounded(.down), width: w, height: h))
        return true
    }
    image.isTemplate = true
    return image
}

/// The box every row symbol is drawn in (points).
private let rowImageBox = NSSize(width: 18, height: 16)

/// Sets a row's words only when they changed: the timer runs refreshState often.
private func updateRow(_ row: NSMenuItem, title: String? = nil, tip: String, ticked: Bool? = nil) {
    if let title, row.title != title { row.title = title }
    if row.toolTip != tip { row.toolTip = tip }
    if let ticked {
        let state: NSControl.StateValue = ticked ? .on : .off
        if row.state != state { row.state = state }
    }
}

extension AppDelegate {
    /// Puts the rows into the menu. Called once at launch.
    func buildMenu() {
        stateRow.isEnabled = false
        for row in [toggleRow, lightsRow, batteryRow, loginRow, helpRow, quitRow] { row.target = self }
        let rows: [(NSMenuItem, MenuRow)] = [(stateRow, .state), (toggleRow, .toggle), (lightsRow, .lights),
                                             (batteryRow, .lowBattery), (loginRow, .login), (helpRow, .help), (quitRow, .quit)]
        for (menuItem, row) in rows {
            menuItem.image = rowImage(row)
            // macOS 27 hides a menu row's image unless the row asks for it (Version 1.3 shipped without this
            // line, and its symbols never showed). selfcheck.sh checks that this line stays.
            if #available(macOS 27.0, *) { menuItem.preferredImageVisibility = .visible }
        }
        helpRow.toolTip = MenuWords.helpTip
        menu.addItem(stateRow)
        menu.addItem(toggleRow)
        menu.addItem(.separator())
        menu.addItem(lightsRow)
        menu.addItem(batteryRow)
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
        loginRow.toolTip = MenuWords.loginTip(needsApproval: login == .requiresApproval)
    }

    /// The sleep state, the face, the menu titles and the tooltips. The timer runs only this part, often,
    /// so it saves a setting or changes a title only when something changed.
    func refreshState() {
        awake = sleepDisabled()
        let now = Date()
        // Awake since: saved when awake mode is first seen on, cleared when it's off.
        var since = Settings.awakeSince
        if awake, since == nil { since = now; Settings.awakeSince = now }
        if !awake, since != nil { since = nil; Settings.awakeSince = nil }
        // The low-battery note is only for normal sleep. Awake mode back on (even from Terminal) ends it.
        if awake, Settings.lowBatterySwitchAt != nil { Settings.lowBatterySwitchAt = nil }
        let lowBatteryAt = awake ? nil : Settings.lowBatterySwitchAt
        let detail = MenuWords.stateDetail(awake: awake, awakeSince: since, lowBatterySwitchAt: lowBatteryAt,
                                           now: now, clock: .system)

        showFace(awake: awake, label: MenuWords.faceLabel(awake: awake))
        let tip = MenuWords.buttonTip(awake: awake, detail: detail)
        if item.button?.toolTip != tip { item.button?.toolTip = tip }

        // The state row: the detail goes on a second line where macOS has one, else into the title, kept short.
        var stateTitle = MenuWords.stateTitle(awake: awake)
        if #available(macOS 14.4, *) {
            let subtitle = detail.isEmpty ? nil : detail
            if stateRow.subtitle != subtitle { stateRow.subtitle = subtitle }
        } else {
            stateTitle = MenuWords.stateOneLine(awake: awake, awakeSince: since, lowBatterySwitchAt: lowBatteryAt, now: now)
        }
        updateRow(stateRow, title: stateTitle, tip: MenuWords.stateTip(awake: awake))
        updateRow(toggleRow, title: MenuWords.toggleTitle(awake: awake), tip: MenuWords.toggleTip(awake: awake))
        updateRow(lightsRow, tip: MenuWords.lightsTip, ticked: lightsOffOnLid)
        updateRow(batteryRow, tip: MenuWords.lowBatteryTip, ticked: Settings.sleepOnLowBattery)
        updateRow(quitRow, title: quitTitle(awake: awake), tip: MenuWords.quitTip(awake: awake))
    }

    func showMenu() {
        refresh()   // the state line's time is fresh when the menu opens
        item.menu = menu
        item.button?.performClick(nil)
    }

    @objc func toggleLogin() {
        guard !busy else { return }
        busy = true
        defer { busy = false }   // as with the other alerts: no switching while one is open
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled {
                try service.unregister()
                Settings.didSetupLogin = true   // the user chose; launch won't override it
            } else if service.status == .requiresApproval {
                // Handled below: opens System Settings.
            } else if !Bundle.main.bundlePath.hasPrefix("/Applications/") {
                // A build-folder copy would register a path the next build deletes.
                loginAlert("Open at Login works only from Applications",
                           "Copy Wakey to /Applications and open it from there, then turn this on.")
            } else {
                try service.register()
                Settings.didSetupLogin = true
            }
        } catch {
            loginAlert("Couldn't change Open at Login",
                       error.localizedDescription + "\n\nYou can also change it in System Settings > General > Login Items.")
        }
        // Needs the user's OK in System Settings.
        if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        refresh()
    }

    /// An alert for the Open at Login row. Clicks on the face queued while it was open are dropped.
    private func loginAlert(_ title: String, _ text: String) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        alert.runModal()
        ignoreClicksUntil = ProcessInfo.processInfo.systemUptime
    }

    @objc func toggleLights() {
        lightsOffOnLid.toggle()
        // Ticked with the lid already shut: act now. Unticked: checkLid stops holding the light at 0,
        // and it comes back as usual when the lid opens.
        if lightsOffOnLid, lidWasClosed { lightsOff() }
        refresh()
    }

    /// Allow Sleep on Low Battery. The low-battery check itself runs on its own timer.
    @objc func toggleLowBattery() {
        Settings.sleepOnLowBattery.toggle()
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
