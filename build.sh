#!/bin/bash
# Builds Wakey.app into ./build.noindex (.noindex keeps Spotlight/Launchpad from listing a second copy). Copy it to /Applications to keep it.
set -euo pipefail
# Work from the script's real folder, even when run through a symlink.
SRC="$0"
while [ -L "$SRC" ]; do
  LINK="$(readlink "$SRC")"
  case "$LINK" in /*) SRC="$LINK" ;; *) SRC="$(dirname "$SRC")/$LINK" ;; esac
done
cd "$(dirname "$SRC")"
APP="build.noindex/Wakey.app"
# The version: two numbers. Bump it for each release and tag the commit v<version> (1.3 -> tag v1.3).
# The build number is worked out from it: major x 100 + minor, so 1.3 = 103 and 2.0 = 200.
VERSION="1.3"
VERSION_RE='^[0-9]{1,3}\.[0-9]{1,2}$'   # the second number stays under 100, or two versions would share a build number
if ! [[ $VERSION =~ $VERSION_RE ]]; then
  echo "build.sh: VERSION must be two numbers like 1.3 (the second one 99 at most), not \"$VERSION\"" >&2
  exit 1
fi
BUILD=$(( 10#${VERSION%%.*} * 100 + 10#${VERSION#*.} ))
# Compile first, so a failed compile doesn't wipe the existing app.
TMPBIN="$(mktemp -t wakey-build)"
STAGE=compiling
# If a step after the compile fails, remove the half-made app, so install.sh can't copy it by mistake.
trap 'rm -f "$TMPBIN"; if [ "$STAGE" = assembling ]; then rm -rf build.noindex; fi' EXIT
# Every Swift file in this folder is part of the app, except make-icon.swift (the app icon tool, built by make-icon.sh).
SOURCES=()
for f in *.swift; do [ "$f" = "make-icon.swift" ] || SOURCES+=("$f"); done
swiftc -O -target "$(uname -m)-apple-macos13" "${SOURCES[@]}" -o "$TMPBIN"
STAGE=assembling
rm -rf build.noindex && mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp AppIcon.icns "$APP/Contents/Resources/"
cp "$TMPBIN" "$APP/Contents/MacOS/Wakey"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Wakey</string>
  <key>CFBundleIdentifier</key><string>com.vinnie.wakey</string>
  <key>CFBundleExecutable</key><string>Wakey</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$BUILD</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$APP"
STAGE=done
echo "Built $APP"
