# 막차각 앱 구조

## 사용자 문제
늦게까지 놀다 귀가하는 사람이 막차를 놓치지 않게, 일어날 시각을 제때 알려준다.

## 결정 (2026-11-29)
- 출시 대상은 Google Play. 이름은 **막차각**. 앱인토스는 하지 않는다.
- **Flutter**를 유지한다. 코드를 재사용해 빨리 출시할 수 있고, 이후 iOS까지 같은 코드로 갈 수 있다.
- 검토한 대안: Kotlin + Jetpack Compose(Android 표준이지만 전부 다시 작성), React Native(알람용 네이티브 코드를 따로 붙여야 함).
- 한계: iOS 빌드에는 macOS가 필요하고, 현재 알람·잠금화면 코드는 Android(Kotlin) 전용이다.

## 현재 상태
| 위치 | 내용 |
|---|---|
| `packages/makcha_engine` | 막차·요금 계산(순수 Dart, 테스트 31개) |
| `lib/features` | 대시보드, 출발 상권, 할증 비교, 도착지 설정, 플랜 B |
| `lib/platform` | 위치, 공유, 네이티브 연결. 플랫폼 차이는 여기에만 둔다 |
| `android/app/src/main/kotlin` | 정각 알람, 잠금화면 카운트다운, 재부팅 복구 |

확인한 것: `flutter analyze`, 앱·게임 테스트 52개, 엔진 테스트 31개, debug APK 빌드(min 24 / target 36).
확인 안 한 것: 실기기·에뮬레이터 실행(에뮬레이터는 화면 프로세스 충돌로 중단), 알람 동작, 터치 반응 시간의 체감, release 서명 빌드.

## 바꿀 것
1. ~~게임 이식~~ **완료(2026-11-30)**: `lib/features/check/`. 판정 규칙(`check_rules.dart`)은 웹 `check.mjs`와 같은 사례로 테스트하고, 선 그리기 채점은 300개 입력에서 웹과 일치함을 확인했다. 규칙을 바꾸면 웹과 앱을 함께 고친다.
2. ~~홈 화면~~ **완료**: 앱의 첫 화면은 `CheckHomeScreen`, 웹의 `/makchagak/`은 이전처럼 막차 화면(`MakchagakApp.checkHome`).
3. **패키지 이름**: `com.makchagak.app`으로 확정(2026-11-29). 출시 후에는 못 바꾼다.
4. **시간표 갱신**: 앱에 박힌 시간표·공휴일을 원격으로 갱신하는 방법을 정한다.
5. **앱 링크**: 공유한 웹 링크가 설치된 앱으로 열리게 한다.

## 웹과의 관계
`sultwihaesseo.vercel.app`은 공유 링크가 열리는 곳으로 유지한다. 앱 소스의 기준은 이 저장소(`imhypeboy/makchagak`)다. 웹의 `/makchagak/` 번들은 이 저장소에서 `flutter build web --release --base-href /makchagak/ --no-web-resources-cdn`으로 만들어 `sultwihaesseo` 저장소의 아카이브에 넣는다. 예전 패치 파일(`makchagak-copy.patch`)은 더 갱신하지 않는다.

## 하지 않을 것
- 음주 상태나 운전 가능 여부를 판정하지 않는다. 게임 결과는 수행 기록일 뿐이다.
- 로그인, 서버 저장, 광고는 첫 버전에 넣지 않는다.
- 백그라운드 위치 권한을 쓰지 않는다.

## 출시 순서
1. 개발자 계정 등록(본인), 테스터 12명 모집
2. 실기기에서 알람 확인 → 서명 키 생성(본인) → App Bundle
3. 막차 기능만으로 비공개 테스트 시작(14일 연속)
4. 테스트 기간에 게임 추가
5. 개인정보처리방침, 데이터 안전, 콘텐츠 등급 작성 후 정식 출시 신청

## 시간표 갱신
1. [공공데이터포털](https://www.data.go.kr/data/15098251/fileData.do)에서 서울교통공사 운행시각표 CSV를 받는다.
2. `packages/makcha_engine/tool/import_metro_timetable.py`의 `SOURCE_DATE`를 새 기준일로 바꾼다. 스토어 설명처럼 기준일을 적은 문서도 함께 고친다.
3. `packages/makcha_engine`에서 실행한다. `lib/src/metro_timetable_data.dart`를 덮어쓴다.

```
python tool/import_metro_timetable.py <CSV 경로>
```

4. `dart test`로 확인한다. 앱에 들어 있는 데이터라 앱을 업데이트해야 반영된다.

## 빌드 참고
Android Studio의 내장 Java가 25면 Gradle 8.14가 실패한다(`What went wrong: 25.0.4`). JDK 17로 빌드한다: PowerShell에서 `$env:GRADLE_OPTS='-Dorg.gradle.java.home=C:/PROGRA~1/Java/jdk-17'; flutter build apk --debug`.

## 정확한 알람 (2026-11-30)
Android 14부터 `SCHEDULE_EXACT_ALARM`은 기본으로 꺼져 있고, 꺼진 상태의 알람은 허용 오차가 1시간이다(에뮬레이터 `dumpsys alarm`의 `window=+1h`로 확인). 그래서 저장 직후 안내 창, 대시보드 경고, 설정 화면 상태를 보여 주고, 권한이 켜지면 다시 예약한다(`lib/features/shared/exact_alarm_notice.dart`). `USE_EXACT_ALARM`은 알람·캘린더 앱에만 허용되는 권한이라 쓰지 않는다.

알림 권한이 꺼져 있으면 막차 화면 진입, 설정 저장, 앱 복귀 때 스낵바로 알리고 알림 설정을 연다(`features/shared/notification_reminder.dart`). 도착지를 정하기 전에는 알리지 않는다.
