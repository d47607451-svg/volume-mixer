#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
APP="dist/Volume Mixer.app"
VERSION=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$APP/Contents/Info.plist")
ARCH="$(uname -m)"
DMG="Volume-Mixer-${VERSION}-macOS-${ARCH}.dmg"
ZIP="Volume-Mixer-${VERSION}-macOS-${ARCH}.zip"
codesign --verify --strict "$APP"
DMGBUILD="${DMGBUILD:-dmgbuild}"
command -v "$DMGBUILD" >/dev/null || { echo 'Install dmgbuild: python3 -m pip install dmgbuild' >&2; exit 1; }
"$DMGBUILD" -s scripts/dmg-settings.py -D "project_root=$PWD" 'Volume Mixer' "dist/$DMG"
/usr/bin/hdiutil verify "dist/$DMG"
(cd dist && shasum -a 256 "$ZIP" "$DMG" > SHA256SUMS.txt)
printf 'Built installer: dist/%s\n' "$DMG"
