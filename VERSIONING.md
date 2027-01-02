# DayMac release policy

Classify the impact on users before choosing a version. File count, lines changed, time spent and number of fixes do not determine the category. Use the highest applicable impact in a combined release.

| Impact | Version | Criteria |
| --- | --- | --- |
| 대형 / Major | X.0.0 | A fundamental change to core workflows, an incompatible data format, or a required user migration. |
| 중형 / Minor | x.Y.0 | A significant new capability or workflow that preserves existing settings and compatibility. |
| 소형 / Patch | x.y.Z | A compatible fix, refinement, or performance improvement within an existing workflow. |

Increment CURRENT_PROJECT_VERSION for every release. Include the impact category, version, and specific changes in the release commit. Explain the impact in the commit body. Write English and Korean release notes in notes/vX.Y.Z.md. Group purely visual changes under UI updates and UI 수정.

## 한국어

사용자에게 미치는 영향이 가장 큰 변경을 기준으로 버전을 정합니다. 변경한 파일 수와 작업량은 기준에 포함하지 않습니다.

- 대형은 핵심 사용 방식이 크게 달라지거나 기존 데이터와 호환되지 않아 사용자 조치가 필요한 변경입니다.
- 중형은 기존 사용 방식과 호환되면서 새로운 기능이나 작업 방식이 생기는 변경입니다.
- 소형은 기존 기능의 오류 수정, 화면 개선, 성능 최적화 등입니다.

릴리스 커밋에 등급과 버전, 구체적인 변경 내용과 분류 이유를 남깁니다. 매번 빌드 번호를 올리고 영어와 한국어로 릴리스 노트를 작성합니다.
기존 기능의 조작 방식만 개선하고 목적과 데이터가 유지되면 소형으로 분류합니다. 예를 들어 기존 위젯의 위치 지정을 드래그로 바꾸는 경우가 해당합니다.
