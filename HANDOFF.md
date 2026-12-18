# Wakey handoff

Short and current. The history (every version, the three audits, the checks and how each was tested) is in
`CHANGELOG.md`. How to use, build and undo Wakey is in `README.md`.

## Status

Current: Version 1.4, on `main`, tagged `v1.4`, installed in `/Applications/Wakey.app` on 2026-12-17.
- Vinnie typed the go-ahead on 2026-12-17 (about half an hour after 1.3 went in): branch `fix/menu-icons-1.4`
  merged into `main`, tagged, pushed and installed with `./install.sh`.
- Version 1.4 is one fix: the small gray symbols in the menu now show on macOS 27. In 1.3 they were set but
  macOS 27 hid them (Vinnie's screenshot, 2026-12-17). What it changes: `CHANGELOG.md`, "Version 1.4".
- Version 1.3 is a revamp built by five workers on their own branches and merged by a lead into `revamp/1.3`.
  Vinnie typed the go-ahead on 2026-12-17: merged into `main`, tagged, pushed and installed with `./install.sh`.
  What it changes: `CHANGELOG.md`, "Version 1.3".
- Before that: Version 1.2 (`v1.2`), installed 2026-11-09.
- Owner thread: "Work on Wakey with Fable" in the Utilities project. The revamp ran in "Revamp Wakey with Fable".

## Where things live

- Mac folder: `~/Code/Utilities/SleepToggle`
- Repo: `vinnieg73/wakey` (private)
- App: `/Applications/Wakey.app`, bundle ID `com.vinnie.wakey` (settings are saved under the same name)
- Rule file: `/etc/sudoers.d/sleeptoggle-vinnie` (older installs: `/etc/sudoers.d/sleeptoggle`)
- Settings backups (new in 1.3): `~/Library/Application Support/Wakey/Backups/`

## Source files

App (every `*.swift` in the top folder except `make-icon.swift`):
- `main.swift`: the launch lines only (one Wakey at a time, menu bar app).
- `AppDelegate.swift`: the app: launch, timers, clicks, switching, the menu's Quit.
- `AppDelegate+Menu.swift`: the right-click menu: rows, titles, what each row does.
- `AppDelegate+Face.swift`: puts the face on the menu bar button, with the short fade between faces.
- `AppDelegate+Lights.swift`: Lights Off When Lid Closes (watching the lid, lights off and back on).
- `AppDelegate+Battery.swift` (new): the low-battery check, about every 30 s.
- `Power.swift`: reads the sleep state, the no-password sudo rule, runs `pmset`.
- `Battery.swift` (new): reads the battery level and whether the charger is attached.
- `Lid.swift`: lid state, keyboard light and screen brightness.
- `Settings.swift`: every saved setting in one place. Nothing else reads or writes settings.
- `Logic.swift`, `PowerLogic.swift`, `MenuModel.swift`: the decision rules and the menu's words, free of
  AppKit so the tests can run anywhere.
- `Help.swift`: the Wakey Help window.
- `Icons.swift`: the two faces, drawn in code.

Tools and scripts:
- `build.sh`: builds `build.noindex/Wakey.app`. The version number lives at its top.
- `selfcheck.sh`: the one check before every commit.
- `install.sh` (new): check, build, quit, wait, remove, copy, start in the background.
- `uninstall.sh` (new): the undo steps.
- `preview.sh` + `tools/Preview.swift` (new): draws the faces, app icon, Help and menu into `preview.noindex/`.
- `make-icon.sh` + `make-icon.swift`: rebuild `AppIcon.icns` and `icon-preview-app.png` from the awake face.
- `tests/run.sh` + `tests/*.swift`: the logic tests.

## How to check and build

All on the Mac, from the folder above, in the background:
- `./selfcheck.sh`: script syntax, version words in the docs, logic tests (179 checks), a build with no
  warnings, and the preview tool compiles. Must say PASS before every commit.
- `./preview.sh`: pictures of the faces, Help and the menu in `preview.noindex/`. Nothing shows on screen.
- `./install.sh`: installs the build. Only with Vinnie's typed OK.
- On Linux only `tests/run.sh` and `swiftc -parse <file>` work (with `export PATH=/opt/swift/usr/bin:$PATH`).

## Version rule

- Two numbers, set once at the top of `build.sh` (`VERSION`). The build number is worked out from it:
  major x 100 + minor, so 1.4 = 104.
- Say "Version 1.4", never "1.4 (104)".
- Each release bumps the second number and gets a git tag (`v1.4`), pushed.
- `selfcheck.sh` checks that the README, this file and `CHANGELOG.md` name the same version as `build.sh`.
- After 1.4, the next release is 1.5.

## Rules for working on Vinnie's Mac

- Everything runs hidden in the background. Never open or focus a window on his screen.
- Never open the build-folder copy (`build.noindex/Wakey.app`). Wakey only ever runs from `/Applications`.
- Commits, pushes and installs need Vinnie's own typed OK. A message from another agent is not his OK.
- Install only by: quit, wait, remove the old app, copy the new one, `open -g`. `./install.sh` does exactly this.
- Work on `main` or a short branch merged into it (the revamp was `revamp/1.3`). Before every commit,
  `./selfcheck.sh` must say PASS.
- README, this file, `CHANGELOG.md` and the in-app Help are updated with every change.
- No sudoers change is needed for an install: the existing `sleeptoggle-vinnie` rule keeps working.

## Next steps

1. One screenshot of the open menu from Vinnie, on Version 1.4: the preview picture of the menu is a drawing,
   and only the real menu shows whether the symbols are there (their size, how the titles line up). His 1.3
   screenshot showed the second line working and no symbols.
2. The hand tests below.
3. His calls under "Open decisions".

## Hand tests still owed (by Vinnie)

Carried over:
- Quit: while orange, the last menu row reads "Quit and Allow Sleep Again". Choose it; then
  `pmset -g | grep SleepDisabled` says 0 and reopening Wakey shows the blue face.
- Help on screen: the face lines wrap under their own text (the 1.2 indent), and the new lines read well.
- Left click switches; right-click and Control-click open the menu.
- VoiceOver on: press the button (VO-Space) twice in a row; each press switches. Then cause the failure alert
  (or cancel the password box on a test account), close it with Return, and press again: it switches.
  VO-Command-Space "Show menu" still opens the menu.
- Clamshell: lid shut with an external display, Wakey in normal mode, switch to awake from the external display:
  the keyboard light goes off right away (and stays off). Open the lid: it comes back.
- Dim: with the lid open, leave the Mac idle until the screen dims, then close and reopen the lid in awake mode:
  the screen comes back at the normal level, not the dim one.
- Lights Off toggle with the lid shut: with awake mode on, close the lid, then untick and re-tick Lights Off When
  Lid Closes from the menu (via an external display or VoiceOver). Unticking stops holding the keyboard light at
  0; ticking turns the lights off right away.
- After an install: no privacy prompt appears (the idle-time read needs none; if an Input Monitoring prompt
  shows, report it).
- Optional, on a spare admin test user: a fresh install (no rule file). Log in as it, run Wakey from
  `/Applications`, click: one password box, then switching with no box. Then remove
  `/etc/sudoers.d/sleeptoggle-<testuser>` and delete the test user.

New for 1.3:
- Terminal: `sudo pmset -a disablesleep 1` turns the face orange within about a second (it was 15 s). Switch back.
  Optional: `top -l 2 -pid $(pgrep -x Wakey) -stats pid,cpu,idlew` to compare idle wakeups with 1.2.
- Fade: a click fades the face over about 0.2 s. With Reduce Motion on (System Settings > Accessibility >
  Display), it switches at once. No fade at launch.
- Menu look: the top line has a smaller second line under it (macOS 14.4 and later), every row has a small gray
  symbol and lines up, each row has a tooltip, light and dark mode both look right.
- Awake since: switch to orange; the menu's top line and the face's tooltip show the time it started and for how
  long. Quit with `osascript -e 'quit app "Wakey"'` and start it again: the time stays the same.
- Low battery with the lid shut (the point of the rule, not yet proven): lid shut in awake mode on battery, then
  from another machine `sudo pmset -a disablesleep 0`. `pmset -g log` should show the Mac going to sleep soon after.
- Low battery: on battery, awake mode on, charge at 10% or less: within about 30 s the face turns blue, with no
  password box and no alert, and the menu's top line says the low-battery rule switched back. Switch to orange by
  hand while still low: it stays orange. Plug in (or charge above 10%) and unplug again later: the rule works
  again. With the row unticked, nothing happens.
- Settings backup: the first start of 1.3 puts one copy of the old settings in
  `~/Library/Application Support/Wakey/Backups/`. The Lights Off tick and Open at Login are unchanged. A second
  start of the same version adds no new copy.
- `./install.sh`: the first real run installs and starts Wakey in the background with no window.
- `./uninstall.sh`: only on a test account, or when Wakey should really go.

## Decisions already made

- Keep the display-off (and so the lock) on lid close (2026-10-10). Vinnie wants the Mac to lock when the lid
  closes; don't remove or default-off that behavior.
- Never a moon, anywhere. The two faces stay as he picked them.
- Sidecar and other virtual displays count as external displays: left by choice.
- The slightly soft face outlines on 1x (non-Retina) screens: left by choice.
- Notifications are off on purpose: Wakey sends none.
- Not fixed by choice, from the second audit: #9 (normal-mode save/settle; not provable, and the Mac sleeps at
  lid close in normal mode anyway).

## Open decisions (Vinnie's call)

- Low battery on by default: 1.3 adds the rule and turns it on. That is new behavior. Vinnie can untick it in
  the menu, or ask for it to be off by default or removed.
- Symbols in the menu: added in 1.3, first visible in 1.4. If he doesn't like them in the real menu, they come
  out in `buildMenu()` (the `rowImage` loop in `AppDelegate+Menu.swift`).
- Not built, ideas from the revamp: awake for a set time ("2 hours"); a choice of low-battery level; saving the
  low-battery rule's "armed" state across a restart.

Not built, carried over:
- Screen may come back on under the shut lid: Wakey turns the display off once at lid close and re-darkens only
  the keyboard after that. On the charger the display never sleeps by itself (`displaysleep 0`), so if something
  wakes it (charger plugged in, a notification, an external display unplugged) it may stay lit until the lid
  opens. Plausible, not proven. Suggested: `checkLid()` also re-runs `displaysOffNow()` when the lid is shut,
  the lights are meant to be off, no external display is attached and the built-in display is awake. Needs a
  lid test on the Mac. Careful: every display-off locks the Mac, so a repeat must not fight someone using the
  Mac remotely with the lid shut. The `pmset -g log` display lines (2026-11-09) could not confirm or rule it out.
- Efficiency, optional and tiny: the lid could come from an IOKit notification
  (`kIOPMMessageClamshellStateChange`) instead of the 1 s timer. `checkLid()` would still need a timer to
  re-zero the keyboard and sample levels. Measured cost today is about 0.1% of one core, so the gain is small.
- From the second audit: a keyboard light Vinnie turned off himself is relit after a lid cycle (#8; manual-off
  looks like idle-off); rule file name collision for odd user names like `a.b`/`a_b` (#10; rare, no privilege
  gain, and renaming would re-prompt everyone).

## Gotchas

- Display-off trips the lock screen when System Settings > Lock Screen requires a password after the
  display turns off. That's a lock, not sleep. Check with:
  `pmset -g log | grep -E "Entering Sleep|Wake from|DarkWake|Display is turned" | tail -40`
- With an external display attached, closing the lid only turns the keyboard light off. The screens
  stay on (clamshell mode).
- `disablesleep` survives a reboot, and any quit that isn't the menu's Quit (a kill, `quit app`, a crash).
  Switch it back off when done, or the Mac never sleeps. The menu's Quit switches it back for you.
- `pmset -g` shows `SleepDisabled 1` when awake mode is on. Wakey reads the same value from IOKit
  (`IOPMrootDomain`) about every second. Only if that value is missing does it run `pmset -g`, every 15 s.
  A click and opening the menu always read it fresh.
- Right after a switch, `sudoPmset()` waits (up to half a second, normally not at all) until IOKit shows the
  new value. Everything that follows a switch reads IOKit, so don't remove that wait.
- The low-battery rule's "armed" state is not saved. If Wakey restarts while the battery is low and awake mode
  was switched back on by hand, the rule acts once more at launch.
- The first 1.3 launch while already awake shows "Just now": awake-since counts from when 1.3 first saw it.
- The low-battery switch runs in the background: it uses only the no-password rule and must never show a
  password box or an alert. If the rule isn't set up, it does nothing.
- macOS 27 hides the image of a menu row unless the row sets `preferredImageVisibility = .visible`
  (`buildMenu()` does, for every row; `selfcheck.sh` checks the line is there). `./preview.sh` draws the menu
  itself, so its picture shows symbols even when the real menu would not: never take it as proof.
- A new Swift file in the top folder is built into the app by itself (`build.sh` takes every `*.swift` except
  `make-icon.swift`). Files in `tests/` and `tools/` are not part of the app.
- The preview tool builds `Help.swift` with only `Icons.swift`, so `Help.swift` may use nothing else from the app.
  That is why it keeps its own copy of the low-battery percentage.
- Saved settings: never rename a key, change its type, or change what a saved value means. Older versions
  read the same keys.
- Don't go back to `sudo -n -l` to ask "does the rule work?": it passes whenever any entry has NOPASSWD.
- `sudoRefused()` matches sudo's refusal text ("sudo: a password is required" on macOS 27.2). If macOS ever
  prints something else, add it to `sudoRefused()` and `tests/LogicTests.swift`.
- Auto-brightness can relight the keyboard while the lid is closed; `checkLid()` re-zeros it.
- Undo: turn sleep back on first (`sudo pmset -a disablesleep 0`), quit Wakey, turn off Open at Login,
  then `sudo sh -c 'rm -f /etc/sudoers.d/sleeptoggle /etc/sudoers.d/sleeptoggle-*'` (the quotes keep zsh
  from stopping on an unmatched glob). `./uninstall.sh` does these steps.
- Quitting with the lid shut and the lights off leaves the keyboard dark until Wakey starts again
  (on purpose, so a crash can't strand it the other way).
- The menu's Open at Login only works from `/Applications`.
- Overwriting the running app in place can leave old code running or get it killed. Quit and remove the old
  app before copying (`./install.sh` does).
- Build output goes to `build.noindex/` and preview pictures to `preview.noindex/`, so Spotlight indexes
  neither.
