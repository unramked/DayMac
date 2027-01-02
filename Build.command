#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
command -v xcodegen >/dev/null || { echo "XcodeGen 설치 필요: brew install xcodegen"; exit 1; }
xcodebuild -version
cat Shared/Schedule.swift Tests/DisplaySources.swift | xcrun swift -
xcodegen generate
args=("ARCHS=arm64 x86_64" ONLY_ACTIVE_ARCH=NO -project DayMac.xcodeproj -scheme DayMac -configuration Release -destination "generic/platform=macOS" -derivedDataPath "$PWD/.build" "DAY_BUNDLE=${DAY_BUNDLE:-studio.local.DayMac}")
if [[ -n "${DAY_TEAM:-}" ]]; then
  args+=("DEVELOPMENT_TEAM=$DAY_TEAM" "DAY_GROUP=${DAY_GROUP:-$DAY_TEAM.DayMacShared}" -allowProvisioningUpdates)
else
  args+=("CODE_SIGNING_ALLOWED=NO" "DAY_GROUP=")
fi
if [[ -n "${DAY_FEED:-}" || -n "${DAY_KEY:-}" ]]; then
  [[ "${DAY_FEED:-}" == https://* && -n "${DAY_KEY:-}" ]] || { echo 'HTTPS 피드와 공개 키가 모두 필요합니다.'; exit 1; }
  args+=("DAY_FEED=$DAY_FEED" "DAY_KEY=$DAY_KEY")
fi
xcodebuild "${args[@]}" build
app="$PWD/.build/Build/Products/Release/DayMac.app"
test -f "$app/Contents/Resources/Editor.html"
version="$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")"
test -s "$app/Contents/Resources/notes/v$version.md"
icon="$(plutil -extract CFBundleIconFile raw "$app/Contents/Info.plist")"
cmp assets/DayMac.icns "$app/Contents/Resources/$icon"
iconutil -c iconset "$app/Contents/Resources/$icon" -o "$PWD/.build/DayMac.iconset"
test -s .build/DayMac.iconset/icon_512x512@2x.png
test -d "$app/Contents/PlugIns/DayWidget.appex"
if [[ -z "${DAY_TEAM:-}" ]]; then
  /usr/bin/codesign --force --deep --sign - "$app"
  echo '로컬 테스트 빌드입니다. 위젯 공유는 Apple 팀 서명이 필요합니다.'
fi
/usr/bin/codesign --verify --deep --strict "$app"
echo "$app"

