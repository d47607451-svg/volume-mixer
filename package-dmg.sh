#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
APP="dist/Volume.app"
VERSION=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$APP/Contents/Info.plist")
ARCH="$(uname -m)"
DMG="dist/Volume-${VERSION}-macOS-${ARCH}.dmg"
codesign --verify --strict "$APP"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
/usr/bin/ditto "$APP" "$STAGE/Volume.app"
ln -s /Applications "$STAGE/Applications"
# Compressed read-only image, standard drag-and-drop install.
/usr/bin/hdiutil create -quiet -ov -volname 'Volume' -srcfolder "$STAGE" -fs HFS+ -format UDZO "$DMG"
/usr/bin/hdiutil verify "$DMG"
(cd dist && shasum -a 256 "Volume-${VERSION}-macOS-${ARCH}.zip" "Volume-${VERSION}-macOS-${ARCH}.dmg" > SHA256SUMS.txt)
printf 'Built installer: %s\n' "$DMG"
