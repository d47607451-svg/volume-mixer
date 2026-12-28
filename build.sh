#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"
APP="dist/Volume.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/Hlasitost" "$APP/Contents/MacOS/Hlasitost"
cp Info.plist "$APP/Contents/Info.plist"
codesign --force --sign "${SIGNING_IDENTITY:--}" --options runtime "$APP"
codesign --verify --strict "$APP"
ditto -c -k --sequesterRsrc --keepParent "$APP" dist/Volume-0.1.0-macOS-arm64.zip
shasum -a 256 dist/Volume-0.1.0-macOS-arm64.zip > dist/SHA256SUMS.txt
printf 'Built: %s\n' "$APP"
