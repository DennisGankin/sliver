#!/bin/bash
# Builds Sliver.app into ./build. Pass "run" to (re)launch it afterwards.
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release

APP="build/Sliver.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp ".build/release/Sliver" "$APP/Contents/MacOS/Sliver"
cp "Info.plist" "$APP/Contents/Info.plist"
codesign --force --sign - "$APP"
echo "Built $APP"

if [[ "${1:-}" == "run" ]]; then
    pkill -x Sliver 2>/dev/null || true
    open "$APP"
fi
