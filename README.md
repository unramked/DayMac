<p align="center">
  <a href="https://github.com/unramked/DayMac/releases/latest"><img alt="Release" src="https://img.shields.io/github/v/release/unramked/DayMac?label=Release&amp;color=008bd2"></a>
  <a href="https://github.com/unramked/DayMac/releases"><img alt="DayMac DMG downloads" src="https://img.shields.io/github/downloads/unramked/DayMac/DayMac.dmg?displayAssetName=false&amp;label=Downloads&amp;color=00a680"></a>
  <img alt="UI · SwiftUI" src="https://img.shields.io/badge/UI-SwiftUI-74ad17">
  <a href="https://github.com/unramked/DayMac/stargazers"><img alt="GitHub stars" src="https://img.shields.io/github/stars/unramked/DayMac?style=flat&amp;label=Stars&amp;color=7840dd"></a>
  <img alt="macOS 14+" src="https://img.shields.io/badge/Platform-macOS%2014%2B-008bd2">
  <a href="https://github.com/unramked/DayMac/actions/workflows/build.yml"><img alt="DMG build" src="https://img.shields.io/github/actions/workflow/status/unramked/DayMac/build.yml?branch=main&amp;label=Build"></a>
</p>
<p align="center"><img src="assets/daymac.svg" width="152" height="152" alt="DayMac"></p>
<h1 align="center">DayMac</h1>
<p align="center"><a href="README.md">English</a> · <a href="README.ko.md">한국어</a></p>

See how many minutes are left in class and where to go next, right from the macOS menu bar.

## Install

[Download DayMac for macOS 14 or later](https://github.com/unramked/DayMac/releases/latest/download/DayMac.dmg) · [Release notes](https://github.com/unramked/DayMac/releases/latest)

Open the DMG and drag **DayMac.app** to Applications.

### If macOS blocks the first launch

DayMac has no Apple Developer ID signature or Apple notarization. If Apple says it cannot check the app for malware, its safety is unverified. **If macOS reports malware, damage or a threat to your Mac, do not open the app.**

Only proceed if you trust the source and have verified that the DMG matches the SHA-256 in this release. After trying to open DayMac, go to **System Settings → Privacy & Security → Open Anyway** for DayMac and confirm **Open**. macOS saves an exception for this app. [Apple’s guide](https://support.apple.com/en-us/102445)

You can also build DayMac locally with Xcode for free. No paid developer membership is needed for personal testing. [Build instructions](https://github.com/unramked/DayMac/blob/main/README.md#local-build)

Starting with 1.0.5, choose automatic updates on first launch. Open **일반** (General) to see the installed version, change your choice or click **업데이트 확인…** (Check for Updates). On older releases, right-click the menu bar icon to check for updates. If the command is missing, quit DayMac and replace the app in Applications with the latest DMG version.

## Plan your week

- Click the menu bar ring to see the current class, the next room and the remaining time.
- Choose a screen corner in General, then move the pointer there to see your progress.
- Drag across empty slots to add a class. Move or resize a class to adjust its time. Use **선택** to edit several classes together.
- For a one-day room or subject change, right-click a class and create a temporary override. Next week's schedule stays intact.

## Feedback

DayMac is still in development. If something breaks or needs improvement, [open an issue](https://github.com/unramked/DayMac/issues). Include your macOS version, DayMac version and steps to reproduce the problem. Remove personal information and credentials before posting.

<a id="local-build"></a>
<details>
<summary>Build from source</summary>

On a Mac with Xcode and Homebrew, run these commands from the repository root. The first build needs internet access for XcodeGen and Sparkle.

```sh
bash Release.command prepare
bash Build.command
open .build/Build/Products/Release/DayMac.app
```

Run `bash Package.command` to create `dist/DayMac.dmg`. The default local build uses ad hoc signing. The menu bar and corner panel use SwiftUI and AppKit, and the timetable editor runs locally in WKWebView.

### Desktop widgets

Sharing a timetable with WidgetKit requires an Apple development team, unique bundle IDs and a shared App Group. Replace the placeholders and enable the same group on both targets.

```sh
DAY_TEAM=TEAMID DAY_BUNDLE=com.example.daymac DAY_GROUP=TEAMID.DayMacShared bash Build.command
```

Move the app to Applications, launch it once and search for **포켓타임** in Edit Widgets. The small widget shows the current class. The medium widget also shows the next one. macOS controls refresh timing.

### Releases

Increase both `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in `project.yml` on main to trigger a signed release. Keep the signing secret in GitHub Actions Secrets.

</details>
