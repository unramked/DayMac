# DayMac · macOS 14 이상

## 로컬 테스트

Xcode가 설치된 Mac에서 압축을 풀고 프로젝트 폴더에서 실행합니다.

```sh
bash Release.command prepare
bash Build.command
open .build/Build/Products/Release/DayMac.app
```

첫 빌드에 Sparkle 패키지를 가져올 인터넷 연결이 필요합니다. 기본 빌드는 임시 서명으로 앱과 메뉴 막대, 모서리를 테스트합니다. 별도 Apple 팀 서명이 없으면 데스크탑 위젯의 공유 저장소는 동작하지 않습니다. Xcode 프로젝트는 실행 시 생성됩니다. 폴더를 저장소 루트에 두면 수동 실행용 GitHub Actions 워크플로도 사용할 수 있습니다.

## 앱 사용

- 시간표에서 ‘선택’을 누르면 체크박스와 일괄 편집 도구가 나타납니다.
- 일반에서 모서리 표시 여부와 네 모서리 중 위치를 고릅니다.
- 메뉴 막대를 우클릭하면 로그인 시 시작과 업데이트 설정이 나타납니다.
- 시간표는 WKWebView에 내장된 로컬 편집기입니다. SwiftUI와 AppKit이 메뉴 막대와 모서리 패널을 그립니다. 브라우저 시안의 데이터는 별개입니다.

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
