# 1.1.4에서 해결한 문제

## 1. 2019년 DB 파일을 열지 못해 앱이 켤 때마다 종료되는 문제

**문제**: v1.0.0이나 v1.0.1에서 1.1.x로 바로 업데이트하면 실행 직후 종료됐습니다. 배포 중이던 1.1.3 코드로 재현해 보니 데이터 파일은 바뀌지 않은 채 남아 있었습니다.

**원인**: 2019년 앱이 만든 Realm 파일은 파일 포맷이 9인데, 1.1.3에 들어 있는 Realm은 포맷 10부터 열 수 있습니다. 스키마 마이그레이션은 파일을 연 다음에 실행되므로 마이그레이션 코드로는 고칠 수 없었습니다. 1.1.x 사용자의 파일은 이미 포맷 24라서 옛 Realm으로 되돌릴 수도 없었습니다.

**해결**: 포맷 9를 읽을 수 있는 realm-core 13.27.0으로 변환기를 만들어 앱에 넣고, 현재 Realm이 파일을 열기 전에 실행합니다. 한 앱에 Realm이 두 버전 들어가므로 변환 함수 하나만 남기고 나머지 심볼은 숨겨 충돌을 막았습니다.

```mermaid
flowchart TD
    A[default.realm] --> B{파일 포맷}
    B -->|10 이상| F[현재 Realm으로 열기]
    B -->|9 이하| C[원본 보관]
    C --> D[복사본을 변환]
    D -->|성공| E[원본 자리에 교체]
    E --> F
    D -->|실패| G[안내 화면 표시<br/>원본 유지]
    F -->|실패| G
```

변환은 복사본에만 하고, 성공했을 때만 `rename`으로 한 번에 교체합니다. 중간에 앱이 꺼져도 원본은 그대로입니다.

```swift
// RealmFilePreparation.swift (일부)
let copyURL = workDirectory.appendingPathComponent("default.realm")
try fileManager.copyItem(at: fileURL, to: copyURL)

var message = [CChar](repeating: 0, count: 512)
guard legacy_realm_upgrade(copyURL.path, &message, message.count) == 0,
      let newFormat = Self.fileFormat(of: copyURL), newFormat >= Self.oldestSupportedFormat else {
    throw PreparationError.upgradeFailed(String(cString: message))
}
guard rename(copyURL.path, fileURL.path) == 0 else {
    throw PreparationError.replaceFailed(errno)
}
```

**결과**: v1.0.0과 v1.0.1 형식의 DB 파일을 열었을 때 그룹, 할 일, 알림 설정이 모두 유지되는 것을 테스트로 확인했습니다. DB를 열지 못하는 다른 경우에도 앱을 종료하지 않고 다시 시도와 문의를 안내합니다.

[RealmFilePreparation.swift](../Todorim/Todorim/Model/Manager/RealmFilePreparation.swift) · [RealmManager.swift](../Todorim/Todorim/Model/Manager/RealmManager.swift) · [변환기 빌드 스크립트](../Todorim/Frameworks/LegacyRealmUpgrade/build-legacy-realm.sh)

## 2. 완료하거나 삭제한 할 일의 알림이 계속 울리는 문제

**문제**: v1에서 만든 반복 알림은 할 일을 완료하거나 삭제해도 계속 울렸고, 앱 안에서 끌 방법이 없었습니다.

**원인**: 리팩토링하면서 알림 식별자가 `dateNoti{그룹}_{할일}`에서 `dateNotification{할일}`로 바뀌었는데, 완료와 삭제 코드는 새 식별자만 지웠습니다.

**해결**: 첫 실행 때 v1 알림을 새 방식으로 옮깁니다. iOS는 아래 두 경우에 알림을 등록하지 못해도 오류를 돌려주지 않아서, 등록 결과를 그대로 믿지 않도록 했습니다.

| 오류 없이 알림이 사라지는 경우 | 처리 |
|:---|:---|
| 알림 권한이 없을 때 등록 | 권한이 있을 때만 옮기고, 없으면 다음 실행에 다시 시도 |
| 예약된 알림이 이미 64개일 때 등록 | 바꿀 v1 알림을 먼저 지워 자리를 만들고, 실패하면 되돌림 |

새 알림이 예약 목록에 실제로 들어갔는지 확인한 뒤에만 v1 알림을 지웁니다.

**결과**: 알림 센터를 프로토콜로 분리하고 가짜 객체로 바꿔 권한 없음, 64개 초과, 등록 실패, 이전 도중 수정 같은 상황을 테스트로 고정했습니다.

[NotificationManager.swift](../Todorim/Todorim/Model/Manager/NotificationManager.swift) · [NotificationTests.swift](../Todorim/TodorimTests/NotificationTests.swift)

## 함께 고친 문제

- 구매 복원을 눌러도 반응이 없던 문제: 결제 결과를 앱 시작부터 받도록 바꾸고 복원 결과를 안내합니다.
- 그룹을 연달아 수정하면 두 번째 수정이 저장되지 않던 문제
- 전면 광고 표시에 실패하면 작성 화면에서 나갈 수 없던 문제
- 완료한 할 일을 수정하면 알림이 다시 켜지던 문제

## 테스트

기존 사용자의 데이터를 지키는 것이 1.1.4의 첫 번째 목표여서, 예전 버전 형식의 DB 파일을 테스트에 넣고 업데이트 과정을 그대로 실행합니다.

| 대상 | 개수 | 확인하는 것 |
|:---|:---:|:---|
| [DB 업데이트](../Todorim/TodorimTests/DatabaseUpgradeTests.swift) | 12 | v1.0.0, v1.0.1, 1.1.3의 DB가 그대로 열리는지, 손상된 파일을 건드리지 않는지 |
| [저장 형식](../Todorim/TodorimTests/DataContractTests.swift) | 5 | Realm 클래스와 컬럼, UserDefaults 키, 알림 식별자를 실수로 바꾸지 않았는지 |
| [알림](../Todorim/TodorimTests/NotificationTests.swift) | 15 | v1 알림 이전, 권한과 64개 제한 처리 |
| [구매](../Todorim/TodorimTests/PurchaseTests.swift) | 6 | 구매, 복원, 실패, 취소 |
| [서비스와 화면](../Todorim/TodorimTests/ServiceTests.swift) | 13 | 할 일과 그룹의 추가·수정·삭제, 첫 실행, 광고 실패 |
| **합계** | **51** | |

DB 파일을 만든 방법은 [Fixtures/README.md](../Todorim/TodorimTests/Fixtures/README.md)에 정리했습니다.
