<img src="store/play-icon-512.png" width="96" alt="막차각 아이콘">

# 막차각

술자리가 길어지는 밤, **자리에서 일어날 시각**을 알려주고 **놓치면 나올 택시비**를 미리 보여주는 앱입니다.

Google Play 출시 준비 중 · `com.makchagak.app` · 1.0.0+1 · Flutter 3.38.5 · Android 중심(웹 빌드 지원)

## 할 수 있는 것

**막차**
- 출발 상권과 도착역으로 일어날 시각과 막차 시각 계산(역까지 걷는 시간 포함)
- 고른 요일 밤(기본 금·토) 잠금화면 카운트다운과 일어날 시각 알림
- 막차 요금과 심야 택시 예상 요금 비교, 시간대별 할증
- 막차를 놓친 뒤의 플랜 B(택시비, 대중교통 길찾기)
- 친구에게 보낼 안내 문구와 경로 링크 공유

**짧은 게임 체크**
- 반응 타일, 숫자 거꾸로, 누르기와 멈추기, 색깔에 집중, 선 따라 그리기
- 결과는 신호등으로 표시

> 게임 결과는 게임을 한 기록일 뿐입니다. 술이 깼는지, 운전해도 되는지는 판정하지 않습니다.

회원가입이 없고, release 빌드에는 인터넷 접속 권한이 없습니다. 위치는 새로고침을 누를 때만 대략 위치를 한 번 확인합니다.

## 구조

| 경로 | 내용 |
|---|---|
| `lib/features/check` | 첫 실행 화면, 게임 홈, 게임 5종, 결과 |
| `lib/features/{dashboard,origin,taxi,settings,plan_b}` | 막차 화면 F-01~F-05 |
| `lib/features/shared` | 권한 안내, 공유 문구, 역 검색 |
| `lib/core` | 디자인 토큰, 모션 토큰, 공통 위젯, 포맷터 |
| `lib/state` | 앱 상태, 알람 일정, 안내 문구 |
| `lib/platform` | 위치·공유·네이티브 연결. 플랫폼 차이는 여기에만 둡니다 |
| `android/app/src/main/kotlin` | 알람, 잠금화면 알림, 재부팅 복구(F-06) |
| `packages/makcha_engine` | 막차·요금 계산(순수 Dart) |
| `server` | 엔진을 HTTP로 여는 API(`/v1/hubs`, `/v1/stations`, `/v1/plan`). 앱은 쓰지 않습니다 |

## 실행

```powershell
flutter pub get
```

```powershell
flutter run
```

```powershell
flutter run -d chrome
```

처음 설치한 Android 앱은 안내 화면 → 게임 홈 순서로 열립니다. 웹 빌드는 막차 화면부터 열립니다.

### 원하는 시각으로 확인하기

```powershell
flutter run --dart-define=DEMO_NOW=2026-11-13T22:43
```

웹에서는 주소에 값을 붙입니다.

```
?now=2026-11-13T22:43&origin=gangnam&dest=suwon   # 일어날 시각 임박
?now=2026-11-14T00:18&origin=gangnam&dest=suwon   # 막차 종료
```

## 검증

```powershell
flutter analyze
```

```powershell
flutter test
```

```powershell
cd packages/makcha_engine; dart test
```

```powershell
cd server; dart test
```

[CI](.github/workflows/ci.yml)가 `main` push와 PR마다 분석, 테스트, 웹 빌드를 돌립니다. Android 빌드는 포함하지 않습니다.

## 빌드

### Android

Android Studio 내장 Java가 25면 Gradle이 실패합니다(`What went wrong: 25.0.4`). JDK 17을 지정합니다.

```powershell
$env:GRADLE_OPTS='-Dorg.gradle.java.home=C:/PROGRA~1/Java/jdk-17'; flutter build apk --debug
```

release 서명은 `android/key.properties`가 있을 때만 적용됩니다(`storeFile`, `storePassword`, `keyAlias`, `keyPassword`). 키와 이 파일은 커밋하지 않습니다.

### 웹 번들

[sultwihaesseo.vercel.app/makchagak](https://sultwihaesseo.vercel.app/makchagak/)에 올리는 번들입니다. 빌드 결과를 `sultwihaesseo` 저장소에 따로 넣어야 반영됩니다.

```powershell
flutter build web --release --base-href /makchagak/ --no-web-resources-cdn
```

> 프로젝트 경로에 한글 같은 비ASCII 문자가 있으면 APK와 웹 release 빌드가 실패합니다. 영문 경로에 클론하세요.

## 알람이 동작하는 방식

1. 설정을 저장하면 앞으로 7일 중 고른 요일의 계획을 Kotlin에 넘깁니다(`AppController.buildSchedule`).
2. 기본 22:30부터 잠금화면 카운트다운을 시작합니다. 일어날 시각이 이르면 더 앞당깁니다.
3. 상태가 바뀌는 시각마다 `AlarmManager` 알람을 겁니다. Flutter 엔진 없이 알림을 그립니다.
4. 재부팅이나 시각 변경 뒤에는 저장된 계획으로 복구합니다.

**권한**: Android 14부터 '알람 및 리마인더'(`SCHEDULE_EXACT_ALARM`)가 기본으로 꺼져 있고, 꺼져 있으면 알람이 최대 1시간 늦어질 수 있습니다. 앱이 안내 창과 경고를 보여 주고, 허용하면 다시 예약합니다. 알림이 꺼져 있으면 스낵바로 알려 줍니다.

## 데이터와 한계

**막차 시각**
- [서울교통공사 운행시각표](https://www.data.go.kr/data/15098251/fileData.do)(2026-09-01 기준), 1~9호선의 공개 운행편. 환승에 5분을 둡니다.
- 시간표로 확인할 수 없는 경로는 '예상'으로 표시하고 알람을 예약하지 않습니다.
- 임시 변경, 지연, 사고는 반영하지 않습니다. 공휴일은 2026~2027년분입니다.
- 시간표는 앱에 들어 있어, 바꾸려면 앱을 업데이트해야 합니다.

```powershell
cd packages/makcha_engine; python tool/import_metro_timetable.py <공식 CSV 경로>
```

**택시비** (예상치)
- [서울 중형택시 요금](https://news.seoul.go.kr/traffic/archives/1659)(2023-02-01 시행). 기본 1.6km 4,800원, 심야 5,800원(22~23시·02~04시) 또는 6,700원(23~02시), 거리 131m당 100·120·140원.
- 시계외 할증 20%는 서울을 시청 중심 반경 14km 원으로 보고 추정합니다.
- 거리는 직선거리 × 1.1이고 정체 시간요금은 빠져 있어, 실제보다 낮게 나올 수 있습니다.

```powershell
cd packages/makcha_engine; dart run tool/print_fares.dart gangnam suwon 2026-11-14T00:18
```

**역 정보**
- 서울의 지하철·전철역과 주요 수도권 역을 지원합니다. 추가 역은 [TAIMS 역사마스터](https://t-data.seoul.go.kr/dataprovide/trafficdataviewfile.do?data_id=36)를 썼고, 기존 좌표·출구·도보 시간과 강남→수원 거리 28.4km, 지하철 1,500원은 시드 값입니다.

## 출시 전에 남은 것

- 실기기 확인: 정각에 잠금화면 알람이 울리는지, 상태 전환, 재부팅 복구, 진동, 공유·지도 앱 연결
- 개인정보처리방침 게시와 앱 안 링크
- 서명 키 생성, App Bundle, 개발자 계정과 비공개 테스트
- 스토어 그래픽 이미지와 스크린샷

전체 목록은 [출시 체크리스트](docs/store/release-checklist.md)에 있습니다.

## 문서

- [구조와 결정 기록](docs/architecture.md)
- [스토어 등록 정보 초안](docs/store/listing.md) · [개인정보처리방침 초안](docs/store/privacy-policy.md) · [출시 체크리스트](docs/store/release-checklist.md)
- [초기 기획·기능 명세](<code_artifact (2).md>) · [프런트엔드 작업 원칙](FE숙지사항.md) · [작업 지침](CLAUDE.md)
