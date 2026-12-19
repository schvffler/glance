#!/bin/zsh
# Builds Glance.app into ./build. Pass --install to copy it to /Applications and launch it.
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release
BIN="$(swift build -c release --show-bin-path)/Glance"
APP="build/Glance.app"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Glance"
cp Resources/Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - "$APP" >/dev/null
echo "Built $APP"

if [[ "${1:-}" == "--install" ]]; then
  pkill -x Glance 2>/dev/null || true
  rm -rf /Applications/Glance.app
  cp -R "$APP" /Applications/Glance.app
  open /Applications/Glance.app
  echo "Installed to /Applications and launched"
fi
