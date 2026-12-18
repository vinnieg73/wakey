# Wakey changelog

What changed in each version, newest first, and why things are the way they are.
The short, current picture is in `HANDOFF.md`. How to use and build Wakey is in `README.md`.

## Version 1.4

Released 2026-12-17: merged into `main`, tagged `v1.4`, installed on the Mac the same evening, on Vinnie's
typed go-ahead. Built on branch `fix/menu-icons-1.4`. Build number 104.

How it was tested: `./selfcheck.sh` PASS on the Mac (179 logic checks, a build with no warnings, the preview
tool compiles). Not tested before release, because it needs real eyes: the look of the symbols in the real
menu. A menu can't be drawn off screen, so the proof is Vinnie's screenshot of the installed 1.4.

### The menu symbols now show
- Version 1.3 gave every menu row a small gray symbol, but on macOS 27 none of them appeared. Vinnie's
  screenshot of the installed 1.3 showed a menu with ticks and no symbols.
- Why: macOS 27 hides the image of a menu row by default. A row has to ask for its image to be shown
  (`preferredImageVisibility = .visible` on the `NSMenuItem`). 1.3 set the images and never asked.
- The fix: `buildMenu()` now asks, for every row, on macOS 27 and later. Older macOS versions show the images
  as before and are not touched.
- Why 1.3 missed it: the menu picture from `./preview.sh` is drawn by the preview tool, not by the real menu,
  so it showed the symbols anyway. The real menu was listed as "not tested before release".
- `selfcheck.sh` has one more check: the line that asks for the images must be in `AppDelegate+Menu.swift`.
- Nothing else changed: same rows, same words, same settings, same faces.

## Version 1.3

Released 2026-12-17: merged into `main`, tagged `v1.3`, installed on the Mac the same evening, on Vinnie's
typed go-ahead. Built on branch `revamp/1.3` (five workers, one lead). Build number 103.

How it was tested: `./selfcheck.sh` PASS on the Mac (Swift 6.4.4, macOS 27.3): 179 logic checks, a build with
no warnings, the preview tool compiles. The new IOKit read and the battery read were compared with `pmset -g`
and `pmset -g batt` on the Mac (same answers; one IOKit read takes about 20 microseconds, `pmset -g` about
82 ms). The fade was measured pixel by pixel off screen (solid all the way, upright). Before and after pictures
were drawn off screen with `./preview.sh`. Not tested before release, because they need real hands: the fade on
a real click, the real menu's look, the low-battery rule at a real 10%, and whether the Mac sleeps at once when
the rule acts with the lid shut (see `HANDOFF.md`, "Hand tests still owed").

### Sleep state read straight from the system
- Wakey now reads the sleep setting (`SleepDisabled`) from the system directly (IOKit, `IOPMrootDomain`, the
  same place the lid state comes from). It no longer starts `pmset -g` for a normal read.
- Because that read costs almost nothing, the face follows a change made elsewhere (for example in Terminal)
  within about a second, not 15 s.
- If the system ever doesn't offer that value, Wakey falls back to `pmset -g`, at the old 15 s pace.

### Low battery
- New menu row: **Allow Sleep on Low Battery**, under Lights Off When Lid Closes. On by default.
- While awake mode is on, the Mac is on battery and the charge is at 10% or less, Wakey switches back to
  normal sleep by itself, so a Mac in a bag can't run flat.
- It only uses the no-password rule. This background switch never shows a password box or an alert.
- It checks about every 30 s.
- It acts once. If you switch awake mode back on by hand while still low, Wakey leaves it on until the Mac
  is back on the charger or above 10%.
- The menu's top line says when this rule switched back ("Battery low, switched back at 3:42 PM"). That note
  goes away the next time awake mode is switched on.
- If the switch fails, nothing changes; it is logged once and tried again 30 s later.
- New behavior that is on by default: Vinnie can untick it, or ask for it to be removed.

### Awake since
- The menu's top line and the face's tooltip show since when the Mac has been staying awake, and for how long.
- The time is saved, so it stays right when Wakey restarts while awake mode is on.

### Menu polish
- Same rows in the same order, plus the one low-battery row. Same titles.
- The top line gets a second, smaller line under it for the details (macOS 14.4 and later; older systems
  show the details on the one line).
- Every row has a small gray symbol, so the titles line up, and a tooltip.
- Only standard menu rows, so it looks and behaves like a system menu. The face is not repeated in the menu.

### Face
- The two faces are unchanged.
- New: a short, gentle fade from one face to the other when it switches (about 0.2 s). No fade when
  Reduce Motion is on, and none at launch.
- New: `./preview.sh` draws the faces, the app icon, the Help window and the menu into pictures in
  `preview.noindex/`, without showing any window.

### Help and docs
- Wakey Help explains the low-battery row and the menu's since-when line. Every line is shorter.
- `HANDOFF.md` is short and current. The history moved here, to `CHANGELOG.md`.
- README covers the new scripts, the low-battery rule and settings backups.

### Safety and scripts
- Settings backup: the first time a new version starts, Wakey saves a copy of the old settings in
  `~/Library/Application Support/Wakey/Backups/`.
- `./install.sh` does the safe install steps: check, build, quit Wakey, wait, remove the old app, copy the
  new one, start it in the background.
- `./uninstall.sh` does the undo steps.
- `./selfcheck.sh` is stricter: it also checks the scripts' syntax, that the docs name the same version as
  `build.sh`, that the build has no warnings, and that the preview tool compiles.
- `build.sh` builds every Swift file in the top folder by itself, refuses a badly written version number, and
  never leaves a half-made app behind.
- Logic tests: 179 checks (45 in Version 1.2).

### Small fixes
- The password box now reads: "Wakey needs your password once. After that, it switches sleep without asking."
- If the rule install can't even start, Wakey now says the switch failed (before, it could carry on as if
  it had worked).
- The two Open at Login alerts now block switching while they are open, like the other alerts.
  "Couldn't change Open at Login" also says where to change it in System Settings.
- `make-icon.sh` keeps the old app icon file if a step fails.
- The code is split into smaller files (`main.swift` was one 427-line file). No behavior change from the split.

### Under the hood
- `main.swift` was split into smaller files (pure move, no behavior change): `main.swift` keeps only the
  launch lines; `Power.swift`, `AppDelegate.swift`, `AppDelegate+Menu.swift`, `AppDelegate+Lights.swift` and
  `AppDelegate+Face.swift` hold the rest.
- `Settings.swift` holds every saved setting in one place (same keys and types as before). New keys for 1.3:
  `sleepOnLowBattery`, `awakeSince`, `lowBatterySwitchAt`.
- `build.sh` compiles every Swift file in the top folder except `make-icon.swift`, so a new file needs no
  edit there.
- New pure-logic files with their own tests: `PowerLogic.swift` (the low-battery rule) and `MenuModel.swift`
  (the menu's words and times).

## Version 1.2 (2026-11-09)

Tagged `v1.2` and installed in `/Applications/Wakey.app` on 2026-11-09.
One cosmetic fix from Vinnie's Help screenshot, which he asked to ship.
- In Wakey Help, the two lines that start with a face wrapped back under the face. They now wrap under their own
  text (a hanging indent: `headIndent` on those two paragraphs only, in `helpText()` in `Help.swift`).
- No change to behavior, wording or the other lines. Tests unchanged (45).

## Version 1.1 (2026-11-09)

The first numbered release. Tagged `v1.1` and installed earlier the same evening as 1.2.
Two changes Vinnie approved from the sweep list, plus the sweep itself.
- Quit from the menu switches back to normal sleep first (`quitFromMenu()`, then in `main.swift`, now in
  `AppDelegate.swift`). While orange the row reads "Quit and Allow Sleep Again". If the switch fails or the
  password box is cancelled, an alert asks "Don't Quit" / "Quit Anyway". A restart, a logout and
  `quit app "Wakey"` (the install steps) don't go through the menu, so they keep the setting: awake mode still
  survives a reboot and an install.
- "Wakey Help" in the menu (`Help.swift`): a standard alert with the app icon, "Version 1.1", and short text with
  the two faces next to their lines. Text is grayscale; the only color is the faces themselves.
- A separator now sits above Help and Quit.
- Rules in `Logic.swift` (`quitTitle`, `quitNeedsWarning`), 7 new checks: `tests/run.sh` says "45 passed, 0 failed".
- How it was tested: `./selfcheck.sh` PASS on the Mac. The Help alert was rendered to a picture off screen and
  looked at (no window opened). Vinnie then sent a screenshot of the real Help window (dark mode): it renders as
  intended. The new Quit is not hand-tested yet (still listed in `HANDOFF.md`).

## Sweep (2026-11-09)

Vinnie asked for a full read of the project: find what's broken, inconsistent, inefficient or no longer needed.
Every file was read; the Mac ran the checks hidden in the background.
- Code: no new bugs found. `./selfcheck.sh` PASS on the Mac (first Mac run: "38 passed, 0 failed",
  "Built build.noindex/Wakey.app", PASS). `swiftc -typecheck` on the (then) four source files: no warnings
  (Swift 6.4.2, macOS 27.2).
- Cost of running: 7 min 14 s of CPU in 4 days 5 hours of uptime (about 0.1% of one core), 13 MB of memory.
  The once-a-second lid check is cheap enough to leave alone.
- sudo wording on macOS 27.2 is still "sudo: a password is required" (what `sudoRefused()` matches).
- No leftovers on the Mac: one prefs file (`com.vinnie.wakey`, 4 keys, all in use), one rule file
  (`sleeptoggle-vinnie`, root:wheel 0440), no old "Sleep Toggle" app, no legacy rule file.
- `IOPMrootDomain` has `SleepDisabled` (checked 2026-11-09; Version 1.3 reads it).
- Fixed: stale lines in the handoff; README build steps (`make-icon.sh` was listed after the install, it has
  to run before `build.sh`; `open -g`); a version and build number in `build.sh` (there was no build number at
  all: before 2026-11-09 every build said 1.0).
- Removed, not used by anything: `awake-eyes-mockups.png`, `icon-preview-awake.png`, `icon-preview-sleep.png`
  (left over from the first commit; still in git history). `icon-preview-app.png` stays: `make-icon.sh` writes it.
- Left for Vinnie as open decisions (see `HANDOFF.md`). He said "go ahead" on the first two (Quit, Help):
  see Version 1.1.

## Self-check (2026-10-25, PR #4)

One self-check command, `./selfcheck.sh`: `tests/run.sh` then `./build.sh` (compile into `build.noindex`, no
launch); PASS / FAIL (n), exit 0/1; without swiftc it prints "needs a Mac" and exits 2.
First run on the Mac 2026-11-09: "38 passed, 0 failed", "Built build.noindex/Wakey.app", PASS.

## Check after AlDente (2026-10-25, read-only)

Vinnie installed AlDente, then removed it (`brew uninstall --zap --cask` while it was open); macOS's own 80%
limit is on.
- Wakey unaffected: binary unchanged (same SHA-1 as 2026-10-23), signature valid, running. Rule file
  `sleeptoggle-vinnie` unchanged (root:wheel 0440, same date). `sudo -n pmset -a disablesleep <current>` exit 0
  while plain `sudo -n` still needs a password, so the rule works. Awake mode was on (`SleepDisabled 1`).
- AlDente gone: no process, helper, launch daemon or agent, or power assertion. Only leftover is
  `~/Library/Preferences/com.apphousekitchen.aldente-pro.plist` (settings only; `hasBeenActivated` false).
- Battery 98%, "AC attached; not charging" is expected with an 80% limit. If it still won't charge below 80%,
  suspect a stuck AlDente charge setting; a restart clears it.

## Off-state check (2026-10-23, read-only, nothing changed)

Question: with Wakey off, does the Mac sleep like stock macOS?
- Code: the only power setting Wakey ever writes is `pmset -a disablesleep 0|1`. `displaysleepnow` is a one-shot
  (screen off now), not a setting. It never touches `sleep`, `displaysleep`, `disksleep` etc., never runs
  `caffeinate`, and never creates an IOPM assertion. Its `beginActivity(.userInitiatedAllowingIdleSystemSleep)`
  (App Nap opt-out) allows sleep and does not show in `pmset -g assertions`.
- Live, Wakey running in normal mode: `SleepDisabled 0`; no Wakey entry in `pmset -g assertions`; no
  `caffeinate` running; Claude Dashboard running but holding no assertion. Wakey leaves nothing behind when off.
- Gap: quitting Wakey while awake mode is on leaves `SleepDisabled 1` (`applicationWillTerminate` only restores
  lights). Closed in Version 1.1: the menu's Quit switches back first.
- Not Wakey: AC Power has `sleep 0` and `displaysleep 0` (on the charger: never idle-sleep, never turn the screen
  off); battery has `displaysleep 30`. No version of Wakey in git history ever set these, and its sudo rule only
  allows `disablesleep`. They match System Settings > Lock Screen "Turn display off on power adapter when inactive:
  Never" and Battery > Options "Prevent automatic sleeping on power adapter when the display is off". They don't
  stop lid-close sleep. The Claude app also holds a NoIdleSleepAssertion
  ("sleep prevented by Claude"), which blocks idle sleep only.
- Lid test passed (2026-10-23, by Vinnie): blue face, no external display, on AC. Log: 14:30:32 "Entering Sleep
  state due to 'Clamshell Sleep'", a 10 s DarkWake (normal Wi-Fi/maintenance wake), back to sleep 14:30:44,
  "Wake from Deep Idle ... lid" at 14:32:41. `SleepDisabled` still 0 after. Off mode sleeps like stock macOS.

## Third audit (2026-10-23, PR #3)

Report `tool-reviews/2026-10-23/wakey.md` in the project's shared files: 0 High, 1 Medium, 4 Low.
Merged into `main` as PR #3 (2026-10-22 23:21), built 23:23 after the merge, installed 23:24.
All 5 findings fixed, in the report's order. Nothing skipped. The decision rules moved into `Logic.swift`
(no AppKit), checked by `tests/LogicTests.swift` via `tests/run.sh` (38 checks).
1. Medium, the "rule already works" check. The old `sudo -n -l pmset ...` passed whenever any rule allows pmset
   and any one entry has NOPASSWD, so with another no-password rule Wakey never installed its own rule and kept
   saying "pmset itself failed". Now a failure counts as pmset's own only when Wakey's rule file (or the legacy
   `/etc/sudoers.d/sleeptoggle`) exists and `sudo -n`'s stderr is not sudo refusing ("a password is required",
   "not allowed to execute", or sudo rejecting a sudoers file: bad mode or owner, parse error). Otherwise it asks
   for the password as before. If sudo still refuses right after a successful install, the alert now says another
   sudo rule overrides Wakey's. The rule install itself (root-owned staging file, umask 0337, root:wheel 0440,
   `visudo -cf`, atomic `mv`) is unchanged.
2. Low, VoiceOver presses. The queued-click time check and the right-click/Control check now apply only to a new
   mouse-up on the button (not an event the button already saw, not one from another window such as the alert).
   Any other press switches. Before, the stale event left behind by the password box or alert dropped the press.
3. Low, switching to awake with the lid already shut (clamshell) now runs Lights Off right away
   (`lightsOff()` still checks the setting and the real sleep state; the lid is read fresh).
4. Low, polling. Reduced, not replaced: the state timer is 15 s (was 5 s) and no longer asks SMAppService
   (that XPC call happens only when the menu opens or after a change). The lid check stays at 1 s, so lid
   edges are caught as before, but in normal mode it reads the light levels only every 5th second. Timers have
   a tolerance (3 s, 0.2 s). Not switched to an IOKit lid notification (`kIOPMMessageClamshellStateChange`):
   it can't be tried without the Mac, and `checkLid()` would still need its timer to re-zero the keyboard and
   sample levels. Trade-offs: a change made in Terminal shows on the icon within ~15 s instead of ~5 s; in
   normal mode the saved light level lags by ~15 s instead of ~3 s; after an out-of-Wakey switch to awake,
   Wakey reads levels at the normal-mode rate until its next 15 s state poll.
   (Version 1.3 reads the sleep state from IOKit, so a Terminal change shows within about a second again.)
5. Low (optional), dimmed screen saved. A screen reading is not kept when there's been no keyboard, mouse or
   trackpad input for 30 s (`CGEventSource.secondsSinceLastEventType`) or the built-in display is asleep
   (`CGDisplayIsAsleep`). Keyboard readings are unchanged (a keyboard light caught mid-fade by "turn off after
   inactivity" can still be saved; that was not in the report). 30 s is a guess at "before the dim": display sleep
   is at least 1 minute of idle; a hand test checks it.

How it was tested (Linux, no Mac): `tests/run.sh` with a Swift 5.10 toolchain, 38 passed / 0 failed;
`swiftc -parse` on all four Swift files; a bug review of the diff (the code-review skill; the Agent tool for a
separate helper wasn't available in that session), whose real findings were fixed (window check by window number,
no "sudo:" prefix rule since sudo warnings still run pmset, settling counted in seconds, 30 s idle limit);
and a type-check of `main.swift` + `Logic.swift` against stub
AppKit/ServiceManagement modules (scratch only, not in the repo), clean. `Lid.swift`'s two additions
(`userIdleSeconds()`, `ScreenLight.isAsleep`) were only parsed, not type-checked. Nothing ran on the Mac
at the time. Since then: built and installed on the Mac 2026-10-22, and `./selfcheck.sh` passed there 2026-11-09.

### Mac test plan for the third audit: what was done
Everything Claude ran was in the background: no `open` of the build-folder copy, no windows on Vinnie's screen.
The hand tests (step 4: clicks, VoiceOver, the lid) are for Vinnie and are still listed in `HANDOFF.md`.
1. DONE 2026-11-09 (`./selfcheck.sh` on `main`: PASS, "45 passed, 0 failed", "Built build.noindex/Wakey.app").
   If the compile fails, `/Applications/Wakey.app` is untouched (`build.sh` compiles to a temp file first).
2. DONE (2026-10-25 "Check after AlDente": the rule works and plain `sudo -n` is refused; 2026-11-09: the refusal
   text is "sudo: a password is required"). The sudo check, without touching sudoers (read-only commands;
   nothing is written to `/etc/sudoers.d`):
   ```bash
   ls -l /etc/sudoers.d/                         # sleeptoggle-vinnie root:wheel 0440; Wakey only checks that it exists
   sudo -k
   sudo -n -l /usr/bin/true; echo "list exit $?"  # the old check's flaw: expect exit 0 (Wakey's NOPASSWD entry is enough)
   sudo -n /usr/bin/true; echo "run exit $?"      # expect "sudo: a password is required", exit 1
   v=$(pmset -g | awk '/SleepDisabled/{print $2}')
   sudo -n /usr/bin/pmset -a disablesleep "$v"; echo "pmset exit $?"   # sets the current value again: exit 0, no output
   ```
   The `-l` line is the false positive the audit found: `sudo -n -l` says yes for a command sudo then refuses
   (if it fails instead, this Mac's sudo doesn't show the flaw; the fix doesn't depend on it either way).
   The `sudo -n /usr/bin/true` line's text must contain "password" (that's what `sudoRefused()` matches).
3. DONE 2026-10-22 23:24: installed (quit, wait, remove, copy, `open -g`).

## Second audit (2026-10-11, PR #2)

Report `tool-reviews/2026-10-11/wakey.md` in the project's shared files. Fixed, merged into `main` (PR #2),
built and installed in `/Applications/Wakey.app` on 2026-10-11 (compiled cleanly).
- Rule install: no temp file anymore. The root shell writes the exact rule text into a root-owned
  staging file in `/etc/sudoers.d`, sets root:wheel 0440, checks it with `visudo -cf`, then moves it
  into place. Same narrow rule, same file name.
- If `pmset` fails but `sudo -n -l` shows the rule already allows it, Wakey shows a "pmset itself failed"
  alert instead of asking for the password again. (Replaced in the third audit: the `sudo -n -l` check was
  wrong, see its fix 1.)
- Clicks while the failure alert is open can't start another switch.
- VoiceOver: the menu bar button has a "Show menu" action (VO-Command-Space on the button). A normal
  click or VoiceOver press still switches.
- Open at Login from the menu: refuses (with an alert) outside `/Applications`; turning it on or off marks
  the login setup as done, so a later launch won't re-register it.
- Lights Off menu item works with the lid shut: unticking stops holding the keyboard light at 0,
  ticking turns the lights off right away.
- Docs: Undo command is zsh-safe, upgrade steps wait for the old copy to quit, README says the lights come
  back on the next launch if Wakey quits with the lid shut. `make-icon.sh` now follows symlinks.
- Not fixed, by choice: #8 (a keyboard light you turned off yourself is relit after a lid cycle; needs a
  design choice since manual-off looks like idle-off), #9 (Normal-mode save/settle; not provable, and the
  Mac sleeps at lid close in Normal mode anyway), #10 (rule file name collision for names like `a.b`/`a_b`;
  rare, no privilege gain, and renaming would re-prompt everyone).

Hand-tested 2026-10-11: the new rule install works (old `/etc/sudoers.d/sleeptoggle` removed, one password prompt
installed `sleeptoggle-vinnie` root:wheel 0440, no staging file left), and a later click switched with no prompt.
Also tested: the VoiceOver "Show menu" action opens the menu without switching; Open at Login from a
build-folder copy refuses to turn on (alert shown, nothing registered). Only the lid-shut Lights Off toggle is
left (still listed in `HANDOFF.md`).

## First audit (2026-10-11, PR #1)

Merged into `main` (PR #1), installed in `/Applications/Wakey.app`, tested by Vinnie on the Mac 2026-10-11.
- Lights are restored only if Wakey was the one that dimmed them.
- It never saves a keyboard level of 0 as the level to come back to.
- A "lights are off" flag is saved to disk. If Wakey crashes, the next launch brings the lights back
  (or waits for the lid to open, if the lid is shut).
- Quitting with the lid closed does not relight the keyboard.
- A click reads the real sleep state first, not a cached one.
- If a switch fails, Wakey shows an alert. Cancelling the password box stays silent.
- Clicks queued behind the password box are ignored.
- Login item: retries on the next launch if it failed, shows the approval prompt in System Settings
  when needed, and only registers from `/Applications` (not the build folder).
- Sudo rule is now one file per user, `/etc/sudoers.d/sleeptoggle-<username>`. It is installed in a
  staging file, checked with `visudo`, then moved into place.
- Timers run in common mode, so they keep going while the menu is open.
- App Nap opt-out, so the lid check isn't delayed.
- Only one Wakey runs at a time.
- Opening the app again brings back a hidden menu bar icon.
- `build.sh` and `make-icon.sh` are safer: a failed compile no longer wipes the old app, they work from
  their own folder (even through a symlink), and they clean up after themselves.

## First version (2026-10-10)

- Menu bar face toggles `pmset -a disablesleep 0|1` (orange/smiling = awake, blue/sleepy = normal sleep).
- One-time password prompt installs a sudo rule scoped to `pmset -a disablesleep 0|1` only.
- Right-click menu: state, switch, Lights Off When Lid Closes, Open at Login, Quit (Wakey Help came in 1.1).
- Lights Off When Lid Closes (default on, only while awake mode is on): on lid close it runs
  `pmset displaysleepnow` and turns the keyboard backlight to 0; lights come back on lid open.
- Decision 2026-10-10: keep the display-off on lid close. Vinnie wants the Mac to lock when the lid closes.
- Verified 2026-10-10 (before the audit fixes): with awake mode on and lid closed from 10:05 to 16:16 EDT,
  the pmset log has zero "Entering Sleep" entries. The Mac stayed awake; the display just turned off.
