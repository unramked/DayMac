#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
case "$1" in
  prepare)
    if [[ -f DayApp.swift ]]; then
      mkdir -p App Widget Shared Config
      cp DayApp.swift Views.swift Editor.html App/
      cp DayWidget.swift Widget/
      cp Schedule.swift Shared/
      cp *.plist *.entitlements Config/
    fi
    command -v xcodegen || HOMEBREW_NO_AUTO_UPDATE=1 brew install xcodegen
    ;;
  public|sign)
    if [[ -z "${DAYMAC_SIGNING_KEY:-}" ]]; then
      echo "::warning::DAYMAC_SIGNING_KEY missing. Only a test artifact will be created."
      exit 0
    fi
    [[ ${#DAYMAC_SIGNING_KEY} -ge 48 ]] || { echo 'Signing key is too short'; exit 1; }
    cat > "$RUNNER_TEMP/DaySigner.swift" <<'SWIFT'
import Foundation
import CryptoKit
let seed = SHA256.hash(data:Data(ProcessInfo.processInfo.environment["DAYMAC_SIGNING_KEY"]!.utf8))
let key = try Curve25519.Signing.PrivateKey(rawRepresentation:Data(seed))
let pub = key.publicKey.rawRepresentation
if CommandLine.arguments.last == "public" {
    print(pub.base64EncodedString())
} else {
    let dmg = try Data(contentsOf:URL(fileURLWithPath:"dist/DayMac.dmg"))
    let signature = try key.signature(for:dmg)
    guard key.publicKey.isValidSignature(signature,for:dmg) else { fatalError("Verification failed") }
    print(signature.base64EncodedString())
}
SWIFT
    if [[ "$1" == public ]]; then
      pub="$(swift "$RUNNER_TEMP/DaySigner.swift" public)"
      echo "DAY_KEY=$pub" >> "$GITHUB_ENV"
      echo "DAY_FEED=https://github.com/unramked/DayMac/releases/latest/download/appcast.xml" >> "$GITHUB_ENV"
    else
      swift "$RUNNER_TEMP/DaySigner.swift" sign > "$RUNNER_TEMP/DaySignature"
    fi
    ;;
  publish)
    app=".build/Build/Products/Release/DayMac.app/Contents/Info.plist"
    version="$(plutil -extract CFBundleShortVersionString raw "$app")"
    build="$(plutil -extract CFBundleVersion raw "$app")"
    [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && "$build" =~ ^[0-9]+$ ]]
    tag="v$version"
    if gh release view "$tag" >/dev/null 2>&1; then
      echo "Existing release $tag was preserved."
      exit 0
    fi
    if [[ ! -s "$RUNNER_TEMP/DaySignature" ]]; then
      echo "::warning::Release held until signing is configured."
      exit 0
    fi
    latest="$(gh api "repos/$GITHUB_REPOSITORY/releases/latest" --jq .tag_name)"
    python3 - "$latest" "$tag" <<'PY'
import sys
def ver(t):return tuple(map(int,t.lstrip('v').split('.')))
if ver(sys.argv[2])<=ver(sys.argv[1]):sys.exit('Increase MARKETING_VERSION')
PY
    if [[ "$latest" != v1.0.0 ]]; then
      gh release download "$latest" -p appcast.xml -D "$RUNNER_TEMP"
      python3 - "$RUNNER_TEMP/appcast.xml" "$build" <<'PY'
import sys,xml.etree.ElementTree as ET,os
root=ET.parse(sys.argv[1])
ns='{http://www.andymatuschak.org/xml-namespaces/sparkle}'
if int(root.findtext('.//'+ns+'version'))>=int(sys.argv[2]):sys.exit('Increase CURRENT_PROJECT_VERSION')
if root.findtext('.//daymacKey')!=os.environ['DAY_KEY']:sys.exit('Signing key changed')
PY
    fi
    [[ "$(plutil -extract SUPublicEDKey raw "$app")" == "$DAY_KEY" ]]
    sha="$(cut -d' ' -f1 dist/DayMac.dmg.sha256)"
    notes="$RUNNER_TEMP/DayMac-notes.md"
    printf 'macOS 14+ · Apple Silicon / Intel · Sparkle Ed25519\n\nSHA-256  %s\n\n' "$sha" > "$notes"
    if [[ -f "notes/$tag.md" ]]; then
      cat "notes/$tag.md" >> "$notes"
      printf '\n\n' >> "$notes"
    fi
    cat INSTALL.md >> "$notes"
    gh release create "$tag" --draft --target "$GITHUB_SHA" --title "DayMac $version" --notes-file "$notes" dist/DayMac.dmg dist/DayMac.dmg.sha256
    asset="https://github.com/$GITHUB_REPOSITORY/releases/download/$tag/DayMac.dmg"
    length="$(stat -f%z dist/DayMac.dmg)"
    signature="$(cat "$RUNNER_TEMP/DaySignature")"
    description="$(python3 - "notes/$tag.md" <<'PY'
import html,sys,pathlib
path=pathlib.Path(sys.argv[1])
text=path.read_text(encoding="utf-8") if path.exists() else ""
for part in text.split("## "):
    lines=part.strip().splitlines()
    if not lines:continue
    items=[html.escape(line[2:]) for line in lines[1:] if line.startswith("- ")]
    print("<h3>"+html.escape(lines[0])+"</h3><ul>"+"".join("<li>"+item+"</li>" for item in items)+"</ul>")
PY
)"
    cat > dist/appcast.xml <<XML
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
<channel><title>DayMac</title><daymacKey>$DAY_KEY</daymacKey><item>
<title>DayMac $version</title><sparkle:version>$build</sparkle:version>
<description><![CDATA[$description]]></description>
<sparkle:shortVersionString>$version</sparkle:shortVersionString>
<sparkle:minimumSystemVersion>14.0</sparkle:minimumSystemVersion>
<enclosure url="$asset" length="$length" type="application/octet-stream" sparkle:edSignature="$signature" />
</item></channel></rss>
XML
    gh release upload "$tag" dist/appcast.xml
    gh release edit "$tag" --draft=false --latest
    ;;
  *) exit 2 ;;
esac
