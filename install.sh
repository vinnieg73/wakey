#!/bin/bash
# Installs this folder's build into /Applications and starts it in the background. The one safe way to install.
# Run it only after Vinnie has typed his OK: it replaces the copy he is using.
#   ./install.sh               runs ./selfcheck.sh first (which also builds); installs only if it says PASS
#   ./install.sh --skip-check  when selfcheck.sh has just passed: installs build.noindex/Wakey.app as it is
# Steps: quit the running Wakey and wait for it, replace /Applications/Wakey.app, start it hidden (open -g, so
# nothing comes to the front), then print the installed version and whether awake mode is on.
# Quitting with `quit app` (not the menu's Quit) keeps the awake setting, so installing never changes whether
# the Mac may sleep. No sudo: it never touches the sudo rule or Open at Login. Safe to run again.
set -euo pipefail
# Work from the script's real folder, even when run through a symlink.
SRC="$0"
while [ -L "$SRC" ]; do
  LINK="$(readlink "$SRC")"
  case "$LINK" in /*) SRC="$LINK" ;; *) SRC="$(dirname "$SRC")/$LINK" ;; esac
done
cd "$(dirname "$SRC")"

BUILT="build.noindex/Wakey.app"
DEST="/Applications/Wakey.app"
die() { echo "install.sh: $*" >&2; exit 1; }

skip_check=false
while [ $# -gt 0 ]; do
  case "$1" in
    --skip-check) skip_check=true ;;
    *) die "unknown option \"$1\" (the only one is --skip-check)" ;;
  esac
  shift
done
[ "$(uname -s)" = "Darwin" ] || die "this installs a Mac app: run it on the Mac"
[ "$(id -u)" -ne 0 ] || die "don't run it with sudo: Wakey must run as you, not as root"

if $skip_check; then
  echo "Skipping the self-check (--skip-check)."
else
  ./selfcheck.sh || die "the self-check did not pass, so nothing was installed"
fi
[ -x "$BUILT/Contents/MacOS/Wakey" ] && [ -f "$BUILT/Contents/Info.plist" ] \
  || die "no finished build in $BUILT: run ./build.sh (or ./selfcheck.sh) first"

# Quit the running copy (this keeps the awake setting) and wait until it has gone. Never kill it.
if pgrep -xq Wakey; then
  echo "Quitting Wakey..."
  osascript -e 'quit app "Wakey"' >/dev/null || echo "  (osascript could not ask it to quit; waiting anyway)"
  waited=0
  while pgrep -xq Wakey; do
    if [ "$waited" -ge 100 ]; then   # 100 x 0.2 s = 20 s
      die "Wakey is still running after 20 s (is a Wakey alert or password box open?). Nothing was changed. Close it, then run ./install.sh --skip-check again."
    fi
    sleep 0.2; waited=$((waited + 1))
  done
fi

# Replace the app. Copying over a running or existing app can leave old code running, so remove it first.
rm -rf "$DEST" || die "could not remove $DEST (nothing new was copied)"
cp -R "$BUILT" "$DEST" \
  || die "copying $BUILT to $DEST failed, so no Wakey is installed now. Fix it, then run ./install.sh --skip-check"

# Start it in the background: -g keeps it from coming to the front (never a plain open).
open -g "$DEST" || die "installed, but \"open -g $DEST\" failed"
waited=0
until pgrep -xq Wakey; do
  [ "$waited" -lt 50 ] || die "installed, but Wakey did not start within 10 s. Try: open -g $DEST"
  sleep 0.2; waited=$((waited + 1))
done

version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$DEST/Contents/Info.plist" 2>/dev/null || echo "unknown")
case "$(pmset -g | awk '/SleepDisabled/{print $2}')" in
  1) awake="on (the Mac stays awake with the lid closed)" ;;
  0) awake="off (normal sleep)" ;;
  *) awake="unknown (pmset -g did not say)" ;;
esac
echo "Installed Wakey Version $version in /Applications, running. Awake mode: $awake."
