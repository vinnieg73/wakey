#!/bin/bash
# Removes Wakey from this Mac: the README's "Undo" steps as one script.
#   ./uninstall.sh            shows the steps, then asks you to type yes
#   ./uninstall.sh --dry-run  only shows the steps; changes nothing
# Sleep is switched back on FIRST: if that fails, it stops and changes nothing else (or the Mac never sleeps again).
# It also stops at any other step that fails. The settings backups are left in place.
set -euo pipefail

APP="/Applications/Wakey.app"
BACKUPS="$HOME/Library/Application Support/Wakey/Backups"
die() { echo "uninstall.sh: $*" >&2; exit 1; }

dry_run=false
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) dry_run=true ;;
    *) die "unknown option \"$1\" (the only one is --dry-run)" ;;
  esac
  shift
done

cat <<STEPS
This removes Wakey, in this order:
  1. Switch sleep back on:   sudo /usr/bin/pmset -a disablesleep 0   (may ask for your password)
  2. Quit Wakey and wait until it has gone.
  3. Remove the app:         rm -rf $APP
  4. Remove the rule files:  sudo sh -c 'rm -f /etc/sudoers.d/sleeptoggle /etc/sudoers.d/sleeptoggle-*'
  5. Remove the settings:    defaults delete com.vinnie.wakey
It keeps the settings backups in: $BACKUPS
STEPS

if $dry_run; then echo "Dry run: nothing was changed."; exit 0; fi
[ "$(uname -s)" = "Darwin" ] || die "this removes a Mac app: run it on the Mac"
[ "$(id -u)" -ne 0 ] || die "don't run it with sudo: run it as yourself (it asks for the password when needed)"

printf 'Type yes to go ahead: '
answer=""
read -r answer || echo
[ "$answer" = "yes" ] || { echo "Nothing was changed."; exit 1; }

# 1. Sleep back on. This matters most, so check it really is off before going on.
echo "1. Switching sleep back on..."
sudo /usr/bin/pmset -a disablesleep 0 \
  || die "could not switch sleep back on. Stopped: nothing else was changed. Try: sudo pmset -a disablesleep 0"
if [ "$(pmset -g | awk '/SleepDisabled/{print $2}')" = "1" ]; then
  die "pmset still says SleepDisabled 1. Stopped: nothing else was changed. Try: sudo pmset -a disablesleep 0"
fi

# 2. Quit Wakey (it can't switch sleep off again once it's gone) and wait. Never kill it.
echo "2. Quitting Wakey..."
if pgrep -xq Wakey; then
  osascript -e 'quit app "Wakey"' >/dev/null || echo "   (osascript could not ask it to quit; waiting anyway)"
  waited=0
  while pgrep -xq Wakey; do
    [ "$waited" -lt 100 ] || die "Wakey is still running after 20 s (is a Wakey alert open?). Sleep is on again; quit Wakey, then run this again."
    sleep 0.2; waited=$((waited + 1))
  done
fi

# 3. The app.
echo "3. Removing $APP..."
rm -rf "$APP" || die "could not remove $APP. Sleep is on again; remove the app in Finder, then run this again."

# 4. The rule files (the quotes keep the * for the root shell, so zsh can't stop on an unmatched pattern).
echo "4. Removing the sudo rule files (asks for your password)..."
sudo sh -c 'rm -f /etc/sudoers.d/sleeptoggle /etc/sudoers.d/sleeptoggle-*' \
  || die "could not remove the rule files in /etc/sudoers.d. Sleep is on again and the app is gone; run this again to retry."

# 5. The saved settings (none saved is fine).
echo "5. Removing the saved settings..."
defaults delete com.vinnie.wakey 2>/dev/null || echo "   (no saved settings)"

echo
echo "Done. Wakey is removed and the Mac sleeps normally."
echo "The settings backups are still in: $BACKUPS (delete that folder if you don't want them)."
echo "Open at Login goes away with the app. If Wakey still shows in System Settings > General > Login Items, remove it there."
