#!/bin/bash
# Wakey self-check: the one command to run before every commit (on the Mac).
#   ./selfcheck.sh          (from any folder)
# 1. Shell syntax: bash -n on every *.sh here and tests/run.sh.
# 2. Version words: VERSION in build.sh is two numbers, and README.md ("## Version" section), HANDOFF.md
#    ("Current: Version <v>") and CHANGELOG.md (a "## Version <v>" heading) all say the same version.
#    Also: Help.swift's copy of the low-battery percent matches PowerLogic.swift.
# 3. tests/run.sh: builds and runs the logic tests (no AppKit, no app launch).
# 4. ./build.sh: compiles the app into build.noindex/Wakey.app (compile only, never launches it; a failed compile
#    leaves the existing build.noindex/ and /Applications/Wakey.app untouched). Any "warning:" line is a FAIL.
# 5. ./preview.sh --compile-only, if preview.sh is here: the preview tool still compiles (draws nothing).
# Steps 1 and 2 run anywhere. Steps 3 to 5 need swiftc, and 4 and 5 need macOS, so this is a Mac check: without them
# it says "needs a Mac" and exits 2 (or 1 if something already failed), so nobody mistakes it for a pass.
# Prints "ok - ..." / "FAIL - ..." lines and a final PASS or FAIL (n). Exit 0 = pass, 1 = fail.
set -uo pipefail
SRC="$0"   # work from the script's real folder, even when run through a symlink (as build.sh does)
while [ -L "$SRC" ]; do
  LINK="$(readlink "$SRC")"
  case "$LINK" in /*) SRC="$LINK" ;; *) SRC="$(dirname "$SRC")/$LINK" ;; esac
done
cd "$(dirname "$SRC")" || exit 1

fails=0
ok()   { echo "ok - $*"; }
fail() { echo "FAIL - $*"; fails=$((fails + 1)); }
indent() { sed 's/^/    /'; }
# Ends the run early when a step can't run here: a fail stays a fail, otherwise exit 2 (never a pass).
not_here() {
  if [ "$fails" -gt 0 ]; then echo "FAIL ($fails) - and the rest needs a Mac (Xcode or the Command Line Tools)"; exit 1; fi
  echo "$1"; exit 2
}

# ---- 1. shell syntax (with /bin/bash: the shell the scripts run with, 3.2 on the Mac) ----
n=0
for f in *.sh tests/run.sh; do
  [ -f "$f" ] || continue
  n=$((n + 1))
  if ! err=$(/bin/bash -n "$f" 2>&1); then printf '%s\n' "$err" | head -5 | indent; fail "shell syntax (bash -n): $f"; fi
done
[ "$fails" -eq 0 ] && ok "shell syntax (bash -n): $n scripts"

# ---- 2. version words (the same version in build.sh and the docs) ----
v=$(sed -n 's/^VERSION="\([^"]*\)".*/\1/p' build.sh | head -1)
if ! printf '%s\n' "$v" | grep -Eq '^[0-9]{1,3}\.[0-9]{1,2}$'; then
  fail "version: VERSION in build.sh must be two numbers like 1.3, found \"$v\""
else
  ok "version: build.sh says $v"
  ve=$(printf '%s' "$v" | sed 's/\./\\./g')   # for grep -E: 1.3 -> 1\.3
  # README: "Version 1.3." inside the "## Version" section (up to the next "## " heading).
  if [ ! -f README.md ]; then fail "version: README.md is missing"
  elif awk '/^## /{inside = ($0 ~ /^## Version[ \t]*$/); next} inside' README.md | grep -Fq "Version $v."; then
    ok "version: README.md says Version $v."
  else fail "version: README.md has no \"Version $v.\" in its \"## Version\" section"; fi
  if [ ! -f HANDOFF.md ]; then fail "version: HANDOFF.md is missing"
  elif grep -Eq "Current: Version $ve([^0-9]|\$)" HANDOFF.md; then ok "version: HANDOFF.md says Current: Version $v"
  else fail "version: HANDOFF.md has no \"Current: Version $v\""; fi
  if [ ! -f CHANGELOG.md ]; then fail "version: CHANGELOG.md is missing (it needs a \"## Version $v\" heading)"
  elif grep -Eq "^## Version $ve([^0-9.]|\$)" CHANGELOG.md; then ok "version: CHANGELOG.md has ## Version $v"
  else fail "version: CHANGELOG.md has no \"## Version $v\" heading"; fi
fi
# Help.swift keeps its own copy of the low-battery percent (it has to build without PowerLogic.swift).
hp=$(sed -n 's/^private let helpLowBatteryPercent = \([0-9][0-9]*\).*/\1/p' Help.swift | head -1)
pp=$(sed -n 's/^let lowBatteryPercent = \([0-9][0-9]*\).*/\1/p' PowerLogic.swift | head -1)
if [ -n "$hp" ] && [ "$hp" = "$pp" ]; then ok "low-battery percent: Help.swift and PowerLogic.swift both say $pp"
else fail "low-battery percent: Help.swift says \"$hp\", PowerLogic.swift says \"$pp\" (they must match)"; fi

# macOS 27 hides menu row images unless each row asks for them. Version 1.3 shipped without that line.
if grep -Fq 'preferredImageVisibility = .visible' 'AppDelegate+Menu.swift'; then
  ok "menu symbols: the rows ask macOS 27 to show their images"
else fail "menu symbols: AppDelegate+Menu.swift no longer sets preferredImageVisibility = .visible (macOS 27 would hide them)"; fi

if ! command -v swiftc >/dev/null 2>&1; then
  echo "skip - logic tests, app build and preview tool: no swiftc on this machine"
  not_here "NOT RUN - needs a Mac (Xcode or the Command Line Tools); exit 2, not a pass"
fi

# ---- 3. logic tests ----
out=$(tests/run.sh 2>&1); rc=$?
res=$(printf '%s\n' "$out" | grep -E '^[0-9]+ passed, [0-9]+ failed$' | tail -1)
if [ $rc -eq 0 ] && [ -n "$res" ] && [ "${res##*, }" = "0 failed" ]; then ok "logic tests (tests/run.sh): $res"
else
  printf '%s\n' "$out" | grep -E '^FAIL: |error:' | head -15 | indent
  [ -z "$res" ] && printf '%s\n' "$out" | tail -8 | indent
  fail "logic tests (tests/run.sh): ${res:-did not compile or run} (exit $rc)"
fi

# ---- 4. app build (macOS only: AppKit, a macOS target and codesign) ----
if [ "$(uname -s)" != "Darwin" ]; then
  echo "skip - app build (build.sh) and preview tool (preview.sh): needs a Mac"
  not_here "NOT COMPLETE - the checks above passed, but the app build needs a Mac (exit 2, not a pass)"
fi
out=$(./build.sh 2>&1); rc=$?
warns=$(printf '%s\n' "$out" | grep -E 'warning:')
if [ $rc -eq 0 ] && printf '%s\n' "$out" | grep -q '^Built build.noindex/Wakey.app'; then
  if [ -n "$warns" ]; then
    printf '%s\n' "$warns" | head -15 | indent
    fail "app build (build.sh): built, but with $(printf '%s\n' "$warns" | wc -l | tr -d ' ') warning line(s)"
  else ok "app build (build.sh): Built build.noindex/Wakey.app, no warnings (not launched)"; fi
else
  errs=$(printf '%s\n' "$out" | grep -E 'error:' | head -15)
  if [ -n "$errs" ]; then printf '%s\n' "$errs"; else printf '%s\n' "$out" | tail -5; fi | indent
  fail "app build (build.sh) failed (exit $rc)"
fi

# ---- 5. preview tool compiles (only once preview.sh exists) ----
if [ -f preview.sh ]; then
  out=$(./preview.sh --compile-only 2>&1); rc=$?
  if [ $rc -eq 0 ]; then ok "preview tool compiles (preview.sh --compile-only)"
  else printf '%s\n' "$out" | tail -8 | indent; fail "preview tool (preview.sh --compile-only) failed (exit $rc)"; fi
fi

if [ "$fails" -gt 0 ]; then echo "FAIL ($fails)"; exit 1; fi
echo "PASS"; exit 0
