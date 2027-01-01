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

맥 메뉴 막대에서 수업이 몇 분 남았는지, 다음 수업은 어디에서 하는지 확인하세요.

## 설치

[macOS 14 이상용 DayMac 다운로드](https://github.com/unramked/DayMac/releases/latest/download/DayMac.dmg) · [릴리즈 노트](https://github.com/unramked/DayMac/releases/latest)

DMG를 열고 **DayMac.app**을 응용 프로그램 폴더로 옮기세요.

### 첫 실행이 차단될 때

DayMac은 Apple Developer ID 서명과 Apple 공증을 받지 않았습니다. Apple이 악성 소프트웨어 유무를 확인할 수 없다는 경고는 앱의 안전성이 검증되지 않았다는 뜻입니다. **악성 소프트웨어가 감지됐거나 앱이 손상됐다는 경고, Mac을 손상시킨다는 경고가 나오면 실행하지 마세요.**

다운로드 출처를 신뢰하고 DMG의 SHA-256 값이 해당 릴리즈에 적힌 값과 일치하는지 확인한 경우에만 진행하세요. DayMac 실행을 시도한 뒤 **시스템 설정 → 개인정보 보호 및 보안**에서 DayMac 옆의 **그래도 열기**를 누르고 **열기**를 선택하세요. macOS는 이 앱에 대한 예외를 저장합니다. [Apple 공식 안내](https://support.apple.com/ko-kr/102445)

개인 테스트용이라면 유료 개발자 멤버십 없이 Xcode로 직접 빌드할 수도 있습니다. [로컬 빌드 안내](https://github.com/unramked/DayMac/blob/main/README.ko.md#local-build)

1.0.5부터 첫 실행 시 자동 업데이트 사용 여부를 선택합니다. **일반**에서 설치 버전을 확인하고 자동 업데이트 설정을 바꾸거나 **업데이트 확인…**을 누르세요. 이전 버전에서는 메뉴 막대 아이콘을 우클릭하세요. 메뉴가 없다면 앱을 종료하고 최신 DMG로 응용 프로그램 폴더의 앱을 교체하세요.

## 주간 시간표 사용법

- 메뉴 막대의 원을 클릭하면 현재 수업과 남은 시간, 다음 수업의 장소를 볼 수 있습니다.
- 일반 설정에서 화면 모서리를 선택하고 해당 위치에 마우스를 올리면 진행 상황이 표시됩니다.
- 빈칸을 드래그해 수업을 추가하세요. 수업을 옮기거나 칸의 길이를 조절해 시간을 바꿀 수 있습니다. 여러 수업을 한꺼번에 편집하려면 **선택**을 누르세요.
- 오늘만 과목이나 강의실이 바뀌면 수업을 우클릭해 임시 시간표를 설정하세요. 다음 주 시간표는 그대로 유지됩니다.

## 문의와 개선 제안

DayMac은 아직 개발 중입니다. 오류가 있거나 수정이 필요한 부분이 있다면 [GitHub Issues](https://github.com/unramked/DayMac/issues)에 문의해 주세요. macOS와 앱 버전, 문제가 발생한 과정을 함께 알려 주시면 도움이 됩니다. 공개 글에 개인정보나 인증 정보는 포함하지 마세요.

<a id="local-build"></a>
<details>
<summary>소스에서 빌드하기</summary>

Xcode와 Homebrew가 설치된 Mac에서 저장소 루트로 이동해 실행하세요.

```sh
bash Release.command prepare
bash Build.command
open .build/Build/Products/Release/DayMac.app
```

첫 빌드에 Sparkle 패키지를 가져올 인터넷 연결이 필요합니다. 기본 빌드는 임시 서명으로 앱과 메뉴 막대, 모서리를 테스트합니다. 별도 Apple 팀 서명이 없으면 데스크탑 위젯의 공유 저장소는 동작하지 않습니다. Xcode 프로젝트는 실행 시 생성됩니다.

## WidgetKit 서명

Apple 개발 팀과 등록한 고유한 앱 ID, 공유 App Group이 필요합니다. 아래 값을 본인의 값으로 바꿉니다. 앱과 확장에 같은 App Group 사용 권한을 설정합니다.

```sh
DAY_TEAM=TEAMID DAY_BUNDLE=com.example.daymac DAY_GROUP=TEAMID.DayMacShared bash Build.command
```

두 타깃의 Signing & Capabilities와 그룹 권한을 확인합니다. 빌드한 앱을 응용 프로그램에 넣고 한 번 실행한 뒤 데스크탑을 우클릭해 위젯 편집에서 포켓타임을 검색합니다. 소형은 현재 일정, 중형은 다음 일정도 표시합니다. 갱신 시점은 macOS가 조정합니다. 팀 서명 빌드는 공유 컨테이너의 Schedule.json을 읽습니다. 로컬 테스트는 Application Support/DayMac/Schedule.json을 사용합니다.

## 업데이트 배포

project.yml의 MARKETING_VERSION과 CURRENT_PROJECT_VERSION을 함께 올려 main에 반영하면 서명된 릴리즈가 게시됩니다. 서명용 개인 키는 GitHub Actions Secrets에서만 관리하세요.

## 로컬 DMG

bash Build.command 실행 후 bash Package.command로 dist/DayMac.dmg를 생성합니다.

</details>
