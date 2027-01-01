#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="$PWD/.build/Build/Products/Release/DayMac.app"
test -x "$app/Contents/MacOS/DayMac"
codesign --verify --deep --strict "$app"
stage="$(mktemp -d)"
mkdir -p dist
ditto "$app" "$stage/DayMac.app"
ln -s /Applications "$stage/Applications"
out="$PWD/dist/DayMac.dmg"
hdiutil create -ov -format UDZO -fs HFS+ -volname "DayMac" -srcfolder "$stage" "$out"
hdiutil verify "$out"
mount="$(mktemp -d)"
hdiutil attach "$out" -mountpoint "$mount" -readonly -nobrowse
trap 'hdiutil detach "$mount"' EXIT
test "$(readlink "$mount/Applications")" = "/Applications"
test -x "$mount/DayMac.app/Contents/MacOS/DayMac"
codesign --verify --strict --deep "$mount/DayMac.app"
lipo "$mount/DayMac.app/Contents/MacOS/DayMac" -verify_arch arm64 x86_64
(cd dist && shasum -a 256 DayMac.dmg > DayMac.dmg.sha256)
