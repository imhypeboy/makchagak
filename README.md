<img src="store/play-icon-512.png" width="96" alt="막차각 아이콘">

# 막차각

술자리가 길어지는 밤, **자리에서 일어날 시각**을 알려주고 **놓치면 나올 택시비**를 미리 보여주는 앱입니다.

- 잠금화면 막차 알람, 심야 택시비 비교, 플랜 B, 경로 공유
- 짧은 게임 체크 5종 (결과는 게임 기록일 뿐, 음주 상태나 운전 가능 여부를 판정하지 않습니다)

Flutter · Android (Google Play 출시 준비 중)

## 실행

```powershell
flutter pub get
```

```powershell
flutter run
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

## 빌드

Android Studio 내장 Java가 25면 실패하므로 JDK 17을 지정합니다.

```powershell
$env:GRADLE_OPTS='-Dorg.gradle.java.home=C:/PROGRA~1/Java/jdk-17'; flutter build apk --debug
```

## 구조

| 경로 | 내용 |
|---|---|
| `lib` | Flutter 앱 |
| `android/app/src/main/kotlin` | 알람과 잠금화면 알림 |
| `packages/makcha_engine` | 막차·요금 계산 |
| `server` | 계산 API (앱은 쓰지 않음) |

막차 시각은 [서울교통공사 운행시각표](https://www.data.go.kr/data/15098251/fileData.do)(2026-09-01 기준)를 바탕으로 하며 지연·임시 변경은 반영하지 않습니다. 택시비는 예상치입니다.

## 문서

[구조와 결정](docs/architecture.md) · [출시 체크리스트](docs/store/release-checklist.md) · [작업 지침](CLAUDE.md)
