<div align="center">

<img src="docs/images/readme/hero.png" width="100%" alt="ToDoRim. 잊기 전에 먼저 두드려 드릴게요. 홈 화면과 그룹 상세 화면">

# ToDoRim

**시간과 장소에 맞춰 먼저 알려 주는 iOS 할 일 앱**

![App Store](https://img.shields.io/itunes/v/1483006749?country=kr&style=flat-square&label=App%20Store&color=0D96F6&logo=appstore&logoColor=white)
![iOS](https://img.shields.io/badge/iOS-16.0+-000000?style=flat-square&logo=apple&logoColor=white)
![Swift](https://img.shields.io/badge/Swift-5-F05138?style=flat-square&logo=swift&logoColor=white)

[<img src="https://developer.apple.com/assets/elements/badges/download-on-the-app-store.svg" height="50" alt="App Store에서 다운로드">](https://apps.apple.com/kr/app/id1483006749)

기획, 디자인, 개발, 배포를 혼자 맡아 2019년에 출시했고 지금도 운영하는 앱입니다.

<img src="docs/images/readme/stats.png" width="100%" alt="평점 4.6 / 5.0 (평가 47개), 누적 다운로드 12.5K+, 누적 세션 113K+, 앱스토어 노출 633K+">

<sub>2026년 1월 기준</sub>

</div>

<br/>

## 주요 기능

<p align="center">
  <img src="docs/images/readme/feature-group.png" width="49%" alt="그룹 카드: 그룹별 할 일과 완료율을 한눈에">
  <img src="docs/images/readme/feature-color.png" width="49%" alt="그룹 색 10가지: 그룹마다 다른 그라데이션 배경">
  <img src="docs/images/readme/feature-time.png" width="49%" alt="시간 알림: 한 번, 매일, 매주, 매월 반복">
  <img src="docs/images/readme/feature-location.png" width="49%" alt="위치 알림: 장소에 도착하거나 출발할 때">
</p>

> "단순하면서 직관적인 앱. 매일 사용하고 있습니다!" (App Store 리뷰)

<br/>

## 1.1.4에서 해결한 문제

<p align="center">
  <img src="docs/images/readme/upgrade.png" width="100%" alt="2019년 버전의 포맷 9 파일은 복사본을 변환해 1.1.4에서 열고, 예전 알림은 새 방식으로 다시 등록하는 과정">
</p>

**2019년 버전에서 업데이트하면 앱이 종료되는 문제**
- **원인**: 2019년 앱의 Realm 파일 포맷(9)을 현재 Realm이 열지 못함
- **해결**: 이전 realm-core로 변환기를 만들어 복사본을 변환하고, 성공했을 때만 원본과 교체
- **결과**: v1.0.0, v1.0.1 DB의 그룹, 할 일, 알림 설정이 유지되는 것을 테스트로 확인

**완료한 할 일의 알림이 계속 울리는 문제**
- **원인**: 리팩토링 때 알림 식별자 규칙이 바뀌어 예전 알림을 지우지 못함
- **해결**: 예전 알림을 새 방식으로 옮기고, 실제로 등록되지 않으면 예전 알림을 유지
- **결과**: 권한이 없거나 알림 64개 제한에 걸리는 상황을 테스트로 확인

[자세한 과정과 테스트 51개 보기](docs/troubleshooting-1.1.4.md)

<br/>

## 구조

<p align="center">
  <img src="docs/images/readme/architecture.png" width="100%" alt="Controller, Service, Repository, RealmManager 순서로 이어지고, Service는 NotificationManager를, RealmManager는 RealmFilePreparation을 사용하는 구조">
</p>

<br/>

## 기술 스택

![Swift](https://img.shields.io/badge/Swift-F05138?style=for-the-badge&logo=swift&logoColor=white)
![UIKit](https://img.shields.io/badge/UIKit-2396F3?style=for-the-badge&logo=uikit&logoColor=white)
![Realm](https://img.shields.io/badge/Realm-39477F?style=for-the-badge&logo=realm&logoColor=white)
![Firebase](https://img.shields.io/badge/Firebase-DD2C00?style=for-the-badge&logo=firebase&logoColor=white)
![AdMob](https://img.shields.io/badge/AdMob-EA4335?style=for-the-badge&logo=googleadmob&logoColor=white)
![StoreKit](https://img.shields.io/badge/StoreKit-0D96F6?style=for-the-badge&logo=appstore&logoColor=white)
![CoreLocation](https://img.shields.io/badge/CoreLocation-39393E?style=for-the-badge)
![UserNotifications](https://img.shields.io/badge/UserNotifications-39393E?style=for-the-badge)
![Hero](https://img.shields.io/badge/Hero-A18CD1?style=for-the-badge)
![SwiftLint](https://img.shields.io/badge/SwiftLint-39393E?style=for-the-badge)
![SwiftGen](https://img.shields.io/badge/SwiftGen-39393E?style=for-the-badge)

<br/>

## 운영 기록

<p align="center">
  <img src="docs/images/readme/history.png" width="100%" alt="2019년 10월 첫 버전 출시, 2020년 9월 월간 다운로드 1,200건과 일간 활성 기기 640대로 최고 기록, 2024년 9월 1.1에서 Service와 Storage 분리, 2026년 12월 1.1.4에서 2019년 버전의 할 일과 알림 복구">
</p>

<br/>

<details>
<summary><b>실행 방법</b></summary>

<br/>

Xcode 26.6에서 확인했습니다. 광고 ID 파일은 저장소에 없으므로 [구글의 테스트용 광고 ID](https://developers.google.com/admob/ios/test-ads)로 만들어 주세요.

```bash
git clone https://github.com/SuniDev/ToDoRim.git
cd ToDoRim/Todorim
mkdir -p Todorim/Secrets

cat > Todorim/Secrets/Secrets-Debug.xcconfig <<'EOF'
GAD_ID = ca-app-pub-3940256099942544~1458002511
GAD_ID_GROUP = ca-app-pub-3940256099942544/4411468910
GAD_ID_TODO = ca-app-pub-3940256099942544/4411468910
EOF
cp Todorim/Secrets/Secrets-Debug.xcconfig Todorim/Secrets/Secrets-Release.xcconfig

open Todorim.xcodeproj
```

`Todorim` 스킴을 골라 시뮬레이터에서 실행합니다. 테스트는 `⌘U`로 실행합니다.

</details>

<br/>

## 링크

- [App Store에서 ToDoRim 보기](https://apps.apple.com/kr/app/id1483006749)
- [1인 앱 개발: 기획부터 배포까지](https://sunidev.tistory.com/29) (개발 과정 블로그)
- 문의: suniapps919@gmail.com
