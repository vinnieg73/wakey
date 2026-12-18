#!/bin/bash
# Builds and runs the logic tests (Logic.swift, PowerLogic.swift and MenuModel.swift: no AppKit, no app launch).
# Works on the Mac and on Linux.
set -euo pipefail
# Work from the project folder (the one above tests/), even when run through a symlink.
SRC="$0"
while [ -L "$SRC" ]; do
  LINK="$(readlink "$SRC")"
  case "$LINK" in /*) SRC="$LINK" ;; *) SRC="$(dirname "$SRC")/$LINK" ;; esac
done
cd "$(dirname "$SRC")/.."
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
swiftc -parse-as-library Logic.swift PowerLogic.swift MenuModel.swift tests/*.swift -o "$TMP/logic-tests"
"$TMP/logic-tests"
