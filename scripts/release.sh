#!/bin/zsh
# Builds a universal (Apple silicon + Intel) Glance.app and zips it for a GitHub release.
# Usage: ./scripts/release.sh 0.1.0
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="${1:?usage: release.sh <version>}"
ARCHS=(--arch arm64 --arch x86_64)

swift build -c release "${ARCHS[@]}"
BIN="$(swift build -c release "${ARCHS[@]}" --show-bin-path)/Glance"

APP="build/release/Glance.app"
ZIP="build/release/Glance-$VERSION.zip"
rm -rf build/release
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Glance"
cp Resources/Info.plist "$APP/Contents/Info.plist"
plutil -replace CFBundleShortVersionString -string "$VERSION" "$APP/Contents/Info.plist"
plutil -replace CFBundleVersion -string "$VERSION" "$APP/Contents/Info.plist"

# No Developer ID certificate: sign locally (ad hoc). Users approve it once in System Settings.
codesign --force --sign - "$APP"
codesign --verify --strict "$APP"

ditto -c -k --keepParent "$APP" "$ZIP"
lipo -archs "$APP/Contents/MacOS/Glance"
echo "Built $ZIP"
