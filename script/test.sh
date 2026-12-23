#!/bin/bash
# Runs Swapview's automated tests. Headless: nothing takes the keyboard, the pointer or focus.
#
#   ./script/test.sh               SwapviewKit unit tests (Swift Testing): window list, filters, search,
#                                  layout, switcher keys, settings storage, contrast table, glyphs, and
#                                  offscreen renders of the sheet and Settings.
#   ./script/test.sh --snapshots D Also keep the offscreen renders in directory D (PNG, light and dark).
#   ./script/test.sh --app         Also build the app (Debug) and run the fixture verification
#                                  (script/build_and_run.sh --verify; no keyboard or mouse events).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SNAPSHOTS=""
APP=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --snapshots) SNAPSHOTS="${2:?directory}"; shift ;;
    --app) APP=1 ;;
    -h|--help) sed -n '2,10p' "$0"; exit 0 ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
  esac
  shift
done

cd "$ROOT/Packages/SwapviewKit"
echo "▸ SwapviewKit tests"
# The build folder stays off the SMB share.
if [[ -n "$SNAPSHOTS" ]]; then export SWAPVIEW_SNAPSHOT_DIR="$SNAPSHOTS"; fi
swift test --scratch-path "$HOME/Library/Caches/Swapview-spm" 2>&1 | grep -E "✔ Test run|✘|error:|warning:" || true
swift test --scratch-path "$HOME/Library/Caches/Swapview-spm" --skip-build > /dev/null 2>&1 \
  || { echo "✗ Unit tests failed" >&2; exit 1; }
echo "✓ Unit tests passed"

if [[ $APP -eq 1 ]]; then
  "$ROOT/script/build_and_run.sh" --verify
fi
