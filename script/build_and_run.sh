#!/bin/bash
# Build Swapview and launch the freshly built .app bundle.
#
#   ./script/build_and_run.sh                 Debug build, stop any running Swapview, launch it.
#   ./script/build_and_run.sh --release       Build the Release configuration instead.
#   ./script/build_and_run.sh --fixtures 20   Debug, with 20 generated windows (never touches real windows).
#   ./script/build_and_run.sh --verify        Debug with fixtures, then run automated checks through the
#                                             Debug automation hook (no keyboard or mouse events). Exits
#                                             non-zero if a check fails.
#   ./script/build_and_run.sh --no-build ...  Launch what's already built.
#
# DerivedData lives outside the SMB drive (~/Library/Developer/Xcode/DerivedData/Swapview-local): a
# DerivedData folder on the share breaks code signing. Builds go through the shared build slot when present.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

CONFIGURATION="Debug"
MODE="run"
FIXTURES=""
BUILD=1
while [[ $# -gt 0 ]]; do
  case "$1" in
    --release) CONFIGURATION="Release" ;;
    --fixtures) FIXTURES="${2:?count}"; shift ;;
    --verify) MODE="verify"; FIXTURES="${FIXTURES:-24}" ;;
    --no-build) BUILD=0 ;;
    -h|--help) sed -n '2,14p' "$0"; exit 0 ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
  esac
  shift
done
if [[ -n "$FIXTURES" && "$CONFIGURATION" == "Release" ]]; then
  echo "Fixtures and --verify use Debug-only hooks; drop --release." >&2
  exit 2
fi

DERIVED="$HOME/Library/Developer/Xcode/DerivedData/Swapview-local"
APP="$DERIVED/Build/Products/$CONFIGURATION/Swapview.app"
mkdir -p "$ROOT/build"

echo "▸ Stopping any running Swapview"
if pgrep -x Swapview >/dev/null 2>&1; then
  osascript -e 'tell application id "com.macloving.swapview" to quit' >/dev/null 2>&1 || true
  for _ in $(seq 1 30); do pgrep -x Swapview >/dev/null 2>&1 || break; sleep 0.1; done
  pkill -x Swapview >/dev/null 2>&1 || true
fi

if [[ $BUILD -eq 1 ]]; then
  echo "▸ Building ($CONFIGURATION)"
  CMD=(xcodebuild -project Swapview.xcodeproj -scheme Swapview -configuration "$CONFIGURATION"
       -derivedDataPath "$DERIVED" -destination 'platform=macOS' -allowProvisioningUpdates build)
  set +e
  if [[ -x "$SLOT" ]]; then "$SLOT" Swapview -- "${CMD[@]}" > build/last-build.log 2>&1; else "${CMD[@]}" > build/last-build.log 2>&1; fi
  STATUS=$?
  set -e
  if [[ $STATUS -ne 0 ]]; then
    grep -E "error:" build/last-build.log | sort -u | head -40 >&2 || true
    echo "✗ Build failed. Full log: build/last-build.log" >&2
    exit $STATUS
  fi
  WARNINGS=$( { grep -E "warning:" build/last-build.log || true; } | { grep -v appintentsmetadataprocessor || true; } | sort -u | wc -l | tr -d ' ')
  echo "✓ Build succeeded ($WARNINGS warnings)"
fi

ARGS=()
if [[ -n "$FIXTURES" ]]; then
  ARGS=(--args -SwapviewFixtures "$FIXTURES" -SwapviewNoOnboarding YES)
fi
echo "▸ Launching Swapview.app"
open -g "$APP" "${ARGS[@]}"
for _ in $(seq 1 100); do PID=$(pgrep -x Swapview || true); [[ -n "$PID" ]] && break; sleep 0.1; done
[[ -n "${PID:-}" ]] || { echo "✗ Swapview did not start" >&2; exit 1; }
echo "✓ Swapview is running (pid $PID). It lives in the menu bar."
[[ "$MODE" == "verify" ]] || exit 0

# --- Verify ---------------------------------------------------------------------------------------------
TOOLS="$ROOT/build/tools"
mkdir -p "$TOOLS"
if [[ ! -x "$TOOLS/swapview-debug" || "$0" -nt "$TOOLS/swapview-debug" ]]; then
  cat > "$TOOLS/swapview-debug.swift" <<'SWIFT'
import Foundation
var info: [String: String] = [:]
for argument in CommandLine.arguments.dropFirst() {
    let parts = argument.split(separator: "=", maxSplits: 1).map(String.init)
    if parts.count == 2 { info[parts[0]] = parts[1] }
}
let reply = FileManager.default.temporaryDirectory.appendingPathComponent("swapview-reply-\(UUID().uuidString).json").path
info["reply"] = reply
DistributedNotificationCenter.default().postNotificationName(Notification.Name("com.macloving.swapview.debug"), object: nil, userInfo: info, deliverImmediately: true)
let deadline = Date().addingTimeInterval(Double(info["timeout"] ?? "20") ?? 20)
while Date() < deadline {
    if let data = FileManager.default.contents(atPath: reply) {
        FileHandle.standardOutput.write(data)
        try? FileManager.default.removeItem(atPath: reply)
        exit(0)
    }
    RunLoop.current.run(until: Date().addingTimeInterval(0.05))
}
FileHandle.standardError.write("timed out waiting for Swapview\n".data(using: .utf8)!)
exit(1)
SWIFT
  swiftc -O -o "$TOOLS/swapview-debug" "$TOOLS/swapview-debug.swift" >/dev/null
fi
DBG="$TOOLS/swapview-debug"
FAIL=0
check() { if eval "$2"; then echo "  ✓ $1"; else echo "  ✗ $1"; FAIL=1; fi; }
val() { python3 -c "import json,sys; d=json.load(sys.stdin); print(d$1)"; }

echo "▸ Verifying with $FIXTURES generated windows"
sleep 1.5
S=$("$DBG" cmd=state); check "Swapview answers" "[[ -n \"\$S\" ]]"
check "Fixture mode is on" "[[ \$(echo '$S' | val \"['fixtures']\") == True ]]"
S=$("$DBG" cmd=open wait=300)
check "Panel opens and is visible" "[[ \$(echo '$S' | val \"['panelVisible']\") == True ]]"
check "Panel shows $FIXTURES windows" "[[ \$(echo '$S' | val \"['count']\") == $FIXTURES ]]"
check "Starts on the previous window (1001)" "[[ \$(echo '$S' | val \"['selected']\") == 1001 ]]"
OPEN=$(echo "$S" | val "['openMs']"); check "Opened within 80 ms ($OPEN ms)" "python3 -c 'import sys; sys.exit(0 if $OPEN < 80 else 1)'"
COLS=$(echo "$S" | val "['columns']")
S=$("$DBG" cmd=key arg=next); check "Tab moves to the next window" "[[ \$(echo '$S' | val \"['selected']\") == 1002 ]]"
S=$("$DBG" cmd=key arg=previous); check "Shift-Tab moves back" "[[ \$(echo '$S' | val \"['selected']\") == 1001 ]]"
S=$("$DBG" cmd=key arg=down); check "Down arrow moves one row ($COLS columns)" "[[ \$(echo '$S' | val \"['selected']\") == \$((1001 + COLS)) ]]"
S=$("$DBG" cmd=key arg=last); check "End selects the last window" "[[ \$(echo '$S' | val \"['selected']\") == \$((1000 + FIXTURES - 1)) ]]"
S=$("$DBG" cmd=key arg=type:term); check "Typing filters (term → Terminal)" "[[ \$(echo '$S' | val \"['visible'][0]\") == Terminal* ]]"
check "Typing latches the panel" "[[ \$(echo '$S' | val \"['mode']\") == latched ]]"
S=$("$DBG" cmd=key arg=type:zzz); check "No matches shows the message" "[[ \$(echo '$S' | val \"['message']\") == Nothing* ]]"
S=$("$DBG" cmd=key arg=escape); check "Esc clears the filter first" "[[ \$(echo '$S' | val \"['count']\") == $FIXTURES && \$(echo '$S' | val \"['panelVisible']\") == True ]]"
BEFORE=$(echo "$S" | val "['count']")
S=$("$DBG" cmd=key arg=perform:close); check "W closes the selected window" "[[ \$(echo '$S' | val \"['count']\") == \$((BEFORE - 1)) ]]"
S=$("$DBG" cmd=key arg=first); SEL=$(echo "$S" | val "['selected']")
S=$("$DBG" cmd=key arg=commit); check "Return switches to the selection and closes" "[[ \$(echo '$S' | val \"['lastSwitched']\") == $SEL && \$(echo '$S' | val \"['panelVisible']\") == False ]]"
S=$("$DBG" cmd=open arg=app wait=300); check "This app's windows shows one app" "[[ \$(echo '$S' | val \"['count']\") -lt $FIXTURES ]]"
"$DBG" cmd=close >/dev/null
"$DBG" cmd=set arg=pictures=0 >/dev/null
S=$("$DBG" cmd=open wait=300); check "Icon-and-title sheet when pictures are off" "[[ \$(echo '$S' | val \"['pictures']\") == 0 ]]"
"$DBG" cmd=close >/dev/null; "$DBG" cmd=set arg=pictures=1 >/dev/null
"$DBG" cmd=set arg=spaces=current >/dev/null
S=$("$DBG" cmd=open wait=300); check "This Space hides other-Space windows" "[[ \$(echo '$S' | val \"['count']\") -lt $FIXTURES ]]"
"$DBG" cmd=close >/dev/null; "$DBG" cmd=set arg=spaces=all >/dev/null
"$DBG" cmd=set arg=exclude=com.apple.Safari >/dev/null
S=$("$DBG" cmd=open wait=300); check "Excluded apps don't appear" "! echo '$S' | grep -q '\"Safari:'"
"$DBG" cmd=close >/dev/null; "$DBG" cmd=set arg=include=com.apple.Safari >/dev/null
S=$("$DBG" cmd=set arg=paused=1); "$DBG" cmd=set arg=paused=0 >/dev/null
S=$("$DBG" cmd=settings arg=windows wait=600); check "Settings window opens" "[[ \$(echo '$S' | val \"['settingsWindow']\") -gt 0 ]]"
"$DBG" cmd=closeSettings >/dev/null
if [[ $FAIL -eq 0 ]]; then echo "✓ Verification passed."; else echo "✗ Verification failed" >&2; exit 1; fi
