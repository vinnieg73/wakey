# Wakey

A menu bar switch that keeps your Mac awake, even with the lid closed.

- **Click** the face to switch: orange and smiling = staying awake, blue and sleepy = normal sleep.
  The face fades gently from one to the other (not when Reduce Motion is on).
- **Right-click** for the menu:
  - the current state (just a label). While orange, a second line says since when the Mac has been staying
    awake, and for how long. After the low-battery rule switched back, it says that instead,
  - the switch (Keep Awake with Lid Closed / Allow Sleep Again),
  - **Lights Off When Lid Closes** (on by default),
  - **Allow Sleep on Low Battery** (on by default),
  - **Open at Login**,
  - **Wakey Help** (what everything does, and the version),
  - **Quit Wakey**. While orange it reads **Quit and Allow Sleep Again**: it switches back to normal sleep, then quits.

Hover over the face or any menu row for a short tip.

## Lights Off When Lid Closes

Only works in awake mode. When you close the lid, Wakey turns the keyboard light off and the screen off.
Turning the screen off locks the Mac. That is on purpose.
If an external display is attached, only the keyboard light goes off (the screens stay on).
The lights come back when you open the lid. If Wakey quits (or crashes) while the lid is shut, they come
back the next time Wakey starts instead.

## Low battery

Only matters in awake mode. When the Mac runs on battery and the charge drops to 10% or less, Wakey switches
back to normal sleep by itself, so a Mac in a bag can't run flat. It checks about every 30 seconds.
It never asks for a password or shows a box for this: it only uses the no-password rule (see below).
The menu's top line then says so, with the time ("Battery low, switched back at 3:42 PM").
If you switch awake mode back on by hand while the battery is still low, Wakey leaves it on. The rule works
again once the Mac has been on the charger or above 10%.
It is on by default. Untick **Allow Sleep on Low Battery** in the menu to turn it off.

## How switching works

It uses `pmset -a disablesleep`. Switching needs an administrator account. The first switch asks for
that password once and installs a rule file, `/etc/sudoers.d/sleeptoggle-<username>` (one file per user).
The rule lets your user run only `pmset -a disablesleep 0|1` without a password.
Older installs may have `/etc/sudoers.d/sleeptoggle` instead. It still works.
The setting survives restarts. Quitting from the menu switches back to normal sleep first, so the Mac is never
left unable to sleep with no icon to switch it back. If that switch fails, Wakey asks before quitting.
A restart, a logout, or quitting Wakey another way (`osascript -e 'quit app "Wakey"'`, as the install steps do)
keeps the setting.

Wakey reads the setting straight from the system. It no longer runs `pmset -g` over and over to find out.
So if you change it somewhere else (for example `sudo pmset -a disablesleep 1` in Terminal), the face follows
within about a second. Only if the system doesn't offer that value does Wakey fall back to `pmset -g`, every 15 s.

## When it's off

In normal mode (blue) the Mac sleeps exactly like stock macOS. Wakey changes no other power setting, runs no
`caffeinate`, and holds no power assertions. Check with `pmset -g` (`SleepDisabled 0`) and
`pmset -g assertions` (no Wakey entry). Tested 2026-10-23: lid close gave "Entering Sleep state due to
'Clamshell Sleep'" in `pmset -g log`.

## Build and install

```bash
./make-icon.sh     # only if the face changed: regenerates AppIcon.icns (run it before installing)
./install.sh       # checks, builds, quits Wakey, waits, removes the old app, copies the new one, starts it
```

`./install.sh` stops at the first step that fails, so a failed check or build leaves the installed app alone.
The new Wakey starts in the background: no window opens. It needs no password, and it never changes whether
the Mac may sleep: awake mode stays as it was. At the end it prints the installed version and the awake state.
`./install.sh --skip-check` skips the self-check, for when it has just passed.

By hand, the same steps. Quit Wakey first and remove the old app, then copy the new one. Copying over the
running app can leave it running old code, or get it killed.

```bash
./build.sh                                   # builds build.noindex/Wakey.app
osascript -e 'quit app "Wakey"'
while pgrep -xq Wakey; do sleep 0.2; done    # wait until the old copy has exited
rm -rf /Applications/Wakey.app
cp -R build.noindex/Wakey.app /Applications/
open -g /Applications/Wakey.app              # -g: start it in the background
```

## Settings backups

When a new version of Wakey starts for the first time, it first saves a copy of your old settings (the menu
ticks and the saved light levels) in `~/Library/Application Support/Wakey/Backups/`. The copy is there in case an
update ever goes wrong. The newest 10 are kept. To put one back: quit Wakey, run
`defaults import com.vinnie.wakey <file>`, start Wakey again.

## Pictures without opening anything

```bash
./preview.sh                     # pictures go into preview.noindex/
./preview.sh --compile-only      # only checks that the preview tool compiles
```

It draws the two faces, the steps of the fade between them, the app icon, the Wakey Help window and the menu
into PNG files. The menu picture is drawn from a row list (`tools/menu-1.3.txt`), it is not a screenshot. No window opens,
nothing appears in the menu bar or the Dock. Give a folder name at the end to put the pictures somewhere else.
The full form is `./preview.sh [--compile-only] [--menu <rows file>] [output folder]`.

## Version

Version 1.4. The number is set once, at the top of `build.sh` (`VERSION`); the build number is worked out
from it. Each release bumps the second number and gets a git tag (`v1.4`). Wakey Help shows it.
What changed in each version is in `CHANGELOG.md`.

## Self-check

Run before every commit, on the Mac (from any folder):

```bash
./selfcheck.sh
```

It checks, one `ok` / `FAIL` line each:
- the logic tests (`tests/run.sh`: the decision rules and the menu's words),
- the scripts' syntax,
- that the README, `HANDOFF.md` and `CHANGELOG.md` name the same version as `build.sh`, and that Help and
  the low-battery rule name the same percentage,
- `./build.sh`, which compiles the app into `build.noindex/Wakey.app` without launching it, with no warnings
  (a failed compile leaves the old build and `/Applications/Wakey.app` alone),
- that the preview tool compiles (`./preview.sh --compile-only`).

Then **PASS** (exit 0) or **FAIL (n)** (exit 1). It needs `swiftc`, so it needs a Mac with Xcode or the
Command Line Tools: anywhere else it says "needs a Mac" and exits 2, which is never a pass. Installing is
a separate step: `./install.sh`.

## Undo

`./uninstall.sh` does it for you: it shows the steps, asks you to type `yes`, switches sleep back on first,
then removes the app, the rule file and the saved settings (the settings backups stay).
`./uninstall.sh --dry-run` only shows the steps. By hand:

Turn sleep back on first, or the Mac will never sleep.

1. Switch Wakey to normal sleep (or run `sudo pmset -a disablesleep 0`).
2. Quit Wakey. Turn off Open at Login (System Settings > General > Login Items), or delete the app.
3. Remove the rule file:

```bash
sudo sh -c 'rm -f /etc/sudoers.d/sleeptoggle /etc/sudoers.d/sleeptoggle-*'
```
