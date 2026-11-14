# 막차각

금·토요일 심야 술자리에서 **자리에서 일어나야 할 마지노선**과 **막차를 놓쳤을 때의 택시 할증 손실액**을 알려주는 심야 귀가 의사결정 앱.

- 기획·기능 명세: [`code_artifact (2).md`](<code_artifact (2).md>)
- 프런트엔드 작업 원칙: [`FE숙지사항.md`](FE숙지사항.md)
- UI 기준: Google Stitch "Core UI Design Specification" 5개 화면

## 구성

| 경로 | 역할 |
| --- | --- |
| `packages/makcha_engine` | 순수 Dart 계산 엔진. 막차 시각, 기상 마지노선, 요금 비교, 할증 구간, 플랜 B 대안을 산출한다. 앱과 서버가 공유한다. |
| `server` | 엔진을 HTTP JSON으로 노출하는 경량 API 서버 (`/v1/plan`, `/v1/hubs`, `/v1/stations`). |
| `lib` | Flutter 앱 (Android · Web 공용 UI). |
| `android/app/src/main/kotlin` | 22:30 정각 알람과 잠금화면 실시간 카운트다운 (Kotlin). |

### 화면

| 명세 | 화면 | 파일 |
| --- | --- | --- |
| F-01 | 메인 대시보드 | `lib/features/dashboard/main_dashboard_screen.dart` |
| F-02 | 출발 상권 선택 | `lib/features/origin/origin_hub_selection_screen.dart` |
| F-03 | 시간대별 택시 할증 비교 | `lib/features/taxi/taxi_surcharge_compare_screen.dart` |
| F-04 | 도착지 및 알림 설정 | `lib/features/settings/destination_settings_screen.dart` |
| F-05 | 심야 귀가 플랜 B | `lib/features/plan_b/missed_train_plan_b_screen.dart` |
| F-06 | 잠금화면 알림 상태 머신 | `android/.../NightAlarmScheduler.kt`, `NightNotifier.kt`, `NightAlarmReceiver.kt` |

디자인 토큰(색·라운드·간격·타이포)은 `lib/core/tokens.dart`, 공통 위젯은 `lib/core/widgets.dart`에 있다.

### 모션

`lib/core/motion.dart`에 Material Design 3 **표준(standard)** 모션 스킴의 스프링 6종을 토큰으로 둔다. 공간 스프링(위치·크기)은 감쇠비 0.9, 효과 스프링(투명도·색)은 임계 감쇠라 눈에 보이는 튕김이 없다.

| 토큰 | 강성 / 감쇠비 | 시간 | 쓰는 곳 |
| --- | --- | --- | --- |
| `fastSpatial` | 1400 / 0.9 | 205ms | 눌림 축소, 토글 썸 |
| `defaultSpatial` | 700 / 0.9 | 290ms | 화면 전환, 값 교체, 대시보드 ↔ 플랜 B |
| `slowSpatial` | 300 / 0.9 | 443ms | 대시보드 카드 진입, 바텀시트 |
| `fastEffects` | 3800 / 1 | 150ms | 나가는 화면 페이드 |
| `defaultEffects` | 1600 / 1 | 231ms | 배지·토글·요일 버튼 색, 페이드 |
| `slowEffects` | 800 / 1 | 326ms | (예비) |

- 대시보드 카드 3장은 앱을 켠 뒤 한 번만 80ms 간격으로 올라온다.
- 초 단위로 바뀌는 카운트다운 숫자에는 모션을 걸지 않는다. 단계가 바뀔 때(여유 → 임박 → 이동 → 종료)만 안내 문구·시각·배지 색이 전환된다.
- OS의 "동작 줄이기"가 켜져 있으면 모든 모션 시간이 0이 된다.

### 잠금화면 자동 방어가 동작하는 방식

1. 설정을 저장하거나 출발 상권을 바꾸면 Flutter가 앞으로 7일 중 선택한 요일의 밤 계획을 계산해 Kotlin으로 넘긴다 (`AppController.buildSchedule`).
2. Kotlin은 계획을 저장하고 상태가 바뀌는 시각마다 `AlarmManager.setExactAndAllowWhileIdle` 알람을 건다. 정확한 알람 권한이 없으면 일반 알람으로 대체한다.
3. 알람이 울리면 Flutter 엔진 없이 `NotificationCompat`으로 알림을 그린다. 초 단위 카운트다운은 `setUsesChronometer` + `setChronometerCountDown`으로 OS가 직접 표시한다.
4. 재부팅·시각 변경 뒤에는 저장된 계획으로 알람을 복구한다.

위치는 사용자가 새로고침을 눌렀을 때만 대략 위치를 1회 조회한다. 백그라운드 위치 권한은 쓰지 않는다.

## 실행

```
flutter pub get
flutter run -d chrome          # 웹
flutter run                    # 연결된 Android 기기
```

API 서버:

```
cd server
dart pub get
dart run bin/server.dart       # http://localhost:8080
```

```
GET /v1/plan?origin=gangnam&destination=suwon&now=2026-11-13T22:43
```

### 특정 시각으로 확인하기

웹에서는 주소에 값을 붙여 시각과 경로를 지정할 수 있다. 공유 링크로도 쓸 수 있다.

```
http://localhost:8123/?now=2026-11-13T22:43&origin=gangnam&dest=suwon   # 기상 임박 (F-01)
http://localhost:8123/?now=2026-11-14T00:18&origin=gangnam&dest=suwon   # 막차 종료 (F-05)
```

기기에서는 `flutter run --dart-define=DEMO_NOW=2026-11-13T22:43`.

## 검증

```
flutter analyze
flutter test
cd packages/makcha_engine && dart test
cd server && dart test
flutter build web --release
flutter build apk --debug
```

같은 검사가 `.github/workflows/ci.yml`에서 push·PR마다 돈다(Android 빌드 제외).

> Windows에서 프로젝트 폴더 경로에 한글 등 비ASCII 문자가 있으면 `flutter build apk`와 `flutter build web --release`가 실패한다(AGP 경로 검사, Flutter 셰이더 컴파일러 `impellerc`). 영문 경로에 클론해서 빌드한다. `flutter run -d chrome`(디버그)과 테스트·분석은 영향이 없다.

## 데이터에 대해 (출시 전 교체 필요)

지금은 실시간 시간표·요금 API 없이 **시드 데이터와 추정식**으로 계산한다.

- 막차는 [서울교통공사 2026-09-01 운행시각표](https://www.data.go.kr/data/15098251/fileData.do)의 평일·토요일·일요일/공휴일 열차에서 해당 목적지에 도달하는 가장 늦은 출발편으로 계산한다. 환승에 5분을 확보하고, 자정 이후 운행은 출발 영업일에 포함한다.
- 공식 시간표는 서울 도시철도 1~9호선의 공개 운행편을 포함한다. 시간표로 연결을 확인할 수 없는 경로는 예상 막차를 표시하며, 해당 시각으로 잠금화면 알람을 예약하지 않는다. 임시 운행 변경은 반영되지 않는다.
- 시간표 갱신 시 `packages/makcha_engine`에서 `python tool/import_metro_timetable.py <공식 CSV 경로>`를 실행한다. 공휴일 데이터는 2026~2027년을 포함한다.
- **강남역 → 수원역**의 거리 28.4km와 지하철 1,500원은 기획서 예시값이다. 플랜 B는 현재 시각의 택시 예상 요금을 보여주고 심야버스·첫차 확인은 카카오맵 대중교통 길찾기로 연결한다.
- **택시비는 서울 중형택시 실제 요금 체계**(2023-02-01 시행, [서울시 공고](https://news.seoul.go.kr/traffic/archives/1659))로 계산한다.
  - 기본요금 1.6km: 주간 4,800원 / 22~23시·02~04시 5,800원 / 23~02시 6,700원
  - 거리요금 131m당: 주간 100원 / 20% 구간 120원 / 40% 구간 140원
  - 시계외 할증 20%: 서울에서 출발해 경기·인천으로 나가는 구간에 더한다. 서울 밖 구간의 비율은 서울을 시청 중심 반경 14km 원으로 보고 추정한다.
  - 정체 때 붙는 시간요금(30초당 100원)과 실제 주행 경로는 반영하지 못한다. 거리는 직선거리 × 1.1이다. 그래서 실제 미터 요금보다 조금 낮게 나올 수 있다.
  - 강남 → 수원 40% 구간은 38,600원으로 계산된다.
  - 요금 확인: `cd packages/makcha_engine && dart run tool/print_fares.dart gangnam suwon 2026-11-14T00:18`
- 역 검색은 서울시 행정경계 안의 지하철·전철역과 기존 수도권 주요 역을 지원한다. 추가 역의 역명·노선·좌표는 [서울시 교통정책지원시스템(TAIMS) 지하철역 역사마스터](https://t-data.seoul.go.kr/dataprovide/trafficdataviewfile.do?data_id=36)를 사용했다. 기존 역 좌표와 대표 출구·도보 시간은 시드 데이터다.

## 사람 확인 대기

에뮬레이터·실기기 없이 만든 부분이라 실제 기기에서 확인이 필요하다.

- [ ] 금·토 22:30에 잠금화면 알림이 켜지고 카운트다운이 초 단위로 줄어드는지
- [ ] 상태 전환(여유 → 임박 → 이동 → 막차 종료)과 알림 버튼 동작
- [ ] Android 13+ 알림 권한, Android 12+ 정확한 알람 권한이 없을 때의 동작
- [ ] 재부팅 후 알람 복구
- [ ] 카카오톡 공유 시트, 카카오 T / 우버 실행 (`kakaot://`, `uber://`)
- [ ] 현위치 갱신: 지상에서 상권 자동 전환, 지하에서 상권 선택 화면으로 넘어가는지
- [ ] 노치·하단 바 안전 영역, 뒤로가기, 백그라운드 복귀
