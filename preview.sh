#!/bin/bash
# Draws Wakey's faces, the switch fade, the app icon, the Help window and a stand-in for the right-click menu
# into PNG files, all off screen: no window is ever shown, nothing goes into the menu bar or the Dock.
#   ./preview.sh [--compile-only] [--menu <rows file>] [output folder]
#   ./preview.sh                         this checkout, into preview.noindex/ (menu rows: tools/menu-1.3.txt)
#   ./preview.sh --compile-only          only checks that the tool compiles (selfcheck uses this)
#   WAKEY_SRC=<folder> ./preview.sh --menu tools/menu-1.2.txt before/
#                                        an older checkout: its Icons.swift, Help.swift, AppIcon.icns and the
#                                        version in its build.sh. The tool itself always comes from this folder.
# Prints each file it writes. Exit 0 = done, 1 = failed, 2 = not a Mac (needs swiftc and AppKit).
set -euo pipefail
CALLER="$PWD"
# Work from the script's real folder, even when run through a symlink.
SELF="$0"
while [ -L "$SELF" ]; do
  LINK="$(readlink "$SELF")"
  case "$LINK" in /*) SELF="$LINK" ;; *) SELF="$(dirname "$SELF")/$LINK" ;; esac
done
cd "$(dirname "$SELF")"
HERE="$PWD"

usage() { echo "usage: ./preview.sh [--compile-only] [--menu <rows file>] [output folder]" >&2; }
die() { echo "preview.sh: $*" >&2; exit 1; }
abs() { case "$1" in /*) printf '%s\n' "$1" ;; *) printf '%s\n' "$CALLER/$1" ;; esac; }   # paths given are from where you ran it

COMPILE_ONLY=0
MENU="$HERE/tools/menu-1.3.txt"
OUT="$HERE/preview.noindex"
OUT_GIVEN=0
while [ $# -gt 0 ]; do
  case "$1" in
    --compile-only) COMPILE_ONLY=1 ;;
    --menu) [ $# -ge 2 ] || { usage; die "--menu needs a rows file"; }; MENU="$(abs "$2")"; shift ;;
    -h|--help) usage; exit 0 ;;
    -*) usage; die "unknown option: $1" ;;
    *) [ "$OUT_GIVEN" = 0 ] || { usage; die "only one output folder, please"; }; OUT="$(abs "$1")"; OUT_GIVEN=1 ;;
  esac
  shift
done

SRC="$(abs "${WAKEY_SRC:-$HERE}")"
for f in Icons.swift Help.swift; do [ -f "$SRC/$f" ] || die "no $f in $SRC"; done
[ -f tools/Preview.swift ] || die "no tools/Preview.swift next to preview.sh"
if [ "$COMPILE_ONLY" = 0 ]; then
  [ -f "$MENU" ] || die "no menu rows file at $MENU"
  [ -f "$SRC/AppIcon.icns" ] || die "no AppIcon.icns in $SRC"
fi
if [ "$(uname -s)" != "Darwin" ] || ! command -v swiftc >/dev/null 2>&1; then
  echo "preview.sh: needs a Mac (swiftc and AppKit); nothing done" >&2
  exit 2
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
cp tools/Preview.swift "$TMP/main.swift"   # main.swift: top-level code is allowed there
FLAGS=()
# The fade picture needs blendedFace() (new in Version 1.3). An older Icons.swift is drawn without it.
if grep -q blendedFace "$SRC/Icons.swift"; then FLAGS+=(-D WAKEY_HAS_BLEND); fi
# Help shows "Version x.y" from the app's Info.plist. Give the tool one, with the version from build.sh.
VERSION=""
if [ -f "$SRC/build.sh" ]; then VERSION="$(sed -n 's/^VERSION="\([^"]*\)".*/\1/p' "$SRC/build.sh" | head -n 1)"; fi
if [ -n "$VERSION" ]; then
  cat > "$TMP/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
</dict></plist>
PLIST
  FLAGS+=(-Xlinker -sectcreate -Xlinker __TEXT -Xlinker __info_plist -Xlinker "$TMP/Info.plist")
fi
# ${FLAGS[@]+...}: an empty list is fine under set -u with the Mac's bash 3.2.
if ! swiftc -O -target "$(uname -m)-apple-macos13" ${FLAGS[@]+"${FLAGS[@]}"} \
    "$SRC/Icons.swift" "$SRC/Help.swift" "$TMP/main.swift" -o "$TMP/wakey-preview"; then
  die "the preview tool did not compile (errors above)"
fi
if [ "$COMPILE_ONLY" = 1 ]; then
  echo "ok - preview tool compiles"
  exit 0
fi
"$TMP/wakey-preview" "$OUT" "$MENU" "$SRC/AppIcon.icns" || die "drawing failed (see above)"
