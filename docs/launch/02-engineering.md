# 2. 기술 검토서 | Android 출시 위험과 대응

[출시 계획](README.md) · 검토 커밋 3e3fea6 · 아래 변경안은 미적용

## 실제 실행 경로

[앱 상태](../../lib/state/app_controller.dart)가 기기 설정과 선택한 경로를 [공유 엔진](../../packages/makcha_engine/lib/src/engine.dart)에 전달한다. [시간표 계산](../../packages/makcha_engine/lib/src/metro_timetable.dart)은 운행 구간을 역순으로 읽어 같은 열차와 환승을 구분한다. 환승 여유는 5분 고정이다. [모델](../../packages/makcha_engine/lib/src/models.dart)은 출발 시각에서 대표 도보 시간을 빼고 그보다 10분 앞선 진동 시각을 계산한다. Kotlin은 전달된 밤별 계획을 저장하고 AlarmManager에 등록한다.

[별도 Dart API](../../server/lib/api.dart)는 health, 거점, 역, 경로 조회를 제공한다. Android 앱의 계산은 이 서버나 서버 배포에 의존하지 않는다. 첫 버전은 오프라인 계산을 보존한다. 별도 API를 공개하려면 now 파라미터의 UTC·오프셋 입력과 서울 영업일 일치, 요청 제한과 로그 범위를 별도 검토한다.

## 출시 전에 결정할 사항

| 우선 | 코드에서 확인한 동작 | 위험과 제안 | 확인 |
|---|---|---|---|
| P0 | AppController.buildSchedule이 영업일 기준 0~6일만 생성. [스케줄러](../../android/app/src/main/kotlin/com/makchagak/app/NightAlarmScheduler.kt)는 저장된 일정을 재등록 | 앱을 열지 않으면 다음 주 예약을 보장하기 어렵다. 첫 버전은 실제 예약 마지막 날짜와 연장 방법을 표시하고 주간 무기한 반복 문구를 피한다. 자동 연장은 별도 검증 후 제공 | A01 |
| P0 | 정확한 알람 권한이 없을 때 일반 알람으로 대체. [수신기](../../android/app/src/main/kotlin/com/makchagak/app/NightAlarmReceiver.kt)는 도착한 코드대로 상태를 표시 | 지연된 ‘10분 뒤’ 알림이 마감 후에 나타날 가능성. 수신 시각의 stateAt으로 재판정하고 지난 진동을 생략한다. 이미 지난 상태로 되돌아가지 않게 한다 | A02 |
| P0 | defenseArmedFor는 플랫폼·경로·설정·요일을 검사한다. 이 조건만으로 OS 전달 여부를 증명할 수 없다 | 알림 권한·채널 차단·정각 허용을 구분한다. ‘설정됨’, ‘시간 지연 가능’, ‘알림 꺼짐’을 분리한다 | A03 |
| P0 | [알림 코드](../../android/app/src/main/kotlin/com/makchagak/app/NightNotifier.kt)의 공개 가시성과 출발·도착역 제목 | 잠금화면에 생활 경로가 보일 수 있다. 공개용 문구는 시각만 표시하고 경로 공개는 선택하도록 한다. 기존 설치의 알림 채널도 확인한다 | A04 |
| P0 | 내장 자료 기준일 2026-09-01. 2026·2027 공휴일만 정의. 05시 이전은 전날 영업일 | 최신 시간표 대조, 데이터 기준일 표시, 미지원 날짜·경로는 예상 안내와 지도 확인을 유지한다. 앱이 권장하는 출발 시각과 실제 승차 가능성은 다르다 | T01~T05 |
| P0 | [대표 출구·도보](../../packages/makcha_engine/lib/src/seed_data.dart)는 표본이고 기본 도보값은 10분. 5분 환승은 모든 역에서 같음 | 대표 상권별 출구와 환승 통로를 검증한다. 확인되지 않은 출구로 이동하도록 지시하지 않는다. 긴 환승은 별도 주의 표시 | T06 |
| P0 | [메시지](../../lib/state/messages.dart)의 공유 URL에 두 역 ID가 담기며 웹은 별도 배포된다 | 공유 직전 포함 항목을 안내한다. 앱과 웹 자료 기준일, 다른 날 링크 재개봉, 추정 경로의 ‘끊겼어’ 단정 표현을 검토한다 | P02 |
| P1 | 기기 시각을 기반으로 영업일을 계산하고 시간대 변경 시 저장된 계획을 재등록 | 해외 시간대, 수동 시각 변경과 서울 시각 비교. 서울 운행 기준을 표시하고 오래된 일정은 재계산 | A05 |

위 항목은 코드에서 식별한 위험이다. 기기에서 모두 재현됐다는 의미는 아니다.

## 내장 데이터 직접 검사

앱의 역 ID 344개는 서로 다르다. 각 요일의 구간 양 끝에 존재하는 역 ID는 404개다. 앱 목록 중 각 요일에 47개 ID가 구간에 등장하지 않았다. 판교(pangyo), 정자(jeongja) 등이 포함된다. 반대로 구간에만 있는 107개 ID는 중간 통과역 등일 수 있다. **이 집계로 경로 지원율이나 정확도를 계산할 수 없다.** 서로 연결되는지, 환승과 첫·막차가 맞는지는 원문 대조가 필요하다.

| 요일 코드 | 구간 행 | 출발 시각 내림차순 | 도착이 출발보다 빠른 행 |
|---|---:|---|---:|
| DAY | 30,374 | 통과 | 0 |
| SAT | 24,568 | 통과 | 0 |
| END | 24,566 | 통과 | 0 |

재현은 저장소 루트에서 아래 코드를 Python 3으로 실행한다. 생성 파일 형식이 바뀌면 검사기도 함께 검토한다.

```python
from pathlib import Path
import re
root = Path("packages/makcha_engine/lib/src")
def read(name):
    return (root / (name + ".dart")).read_text(encoding="utf-8")
ids = re.findall(r"\bid: '([^']+)'", read("seed_data") + read("seoul_stations"))
assert len(ids) == len(set(ids))
print("stations", len(ids))
for day in ("DAY", "SAT", "END"):
    data = read("metro_timetable_data").split("'" + day + "': '''")[1].split("'''")[0]
    rows = [line.split(",") for line in data.strip().splitlines()]
    times = [int(row[0]) for row in rows]
    assert times == sorted(times, reverse=True)
    assert all(len(r)==5 and int(r[0]) <= int(r[1]) for r in rows)
    stops = {s for row in rows for s in row[2:4]}
    print(day, len(rows), len(stops), len(set(ids)-stops), len(stops-set(ids)))
    print("absent:", sorted(set(ids)-stops)[:10])
```

## 시간표 교체와 되돌리기

1. [공식 자료](https://www.data.go.kr/data/15098251/fileData.do)의 제공 범위, 기준일, 사용 조건과 임시 변경 공지를 확인한다. 원본 파일 식별값, 다운로드 일자, 적용일과 담당자를 기록한다.
2. 별도 브랜치에서 [가져오기 절차](../architecture.md#시간표-갱신)에 따라 생성한다. 공휴일은 별도 검토한다. 앱·웹·스토어 문구·고정 테스트 자료의 날짜를 맞춘다.
3. 위 검사, 경로별 전후 차이, 평일·토요일·휴일별 직통과 환승 원문 대조를 실행한다. 차이를 새 정답으로 일괄 덮어쓰지 않는다.
4. 이전 버전에서 예약 후 새 버전을 설치해 기존 알람이 남는지 검사한다. 업데이트 수신 시 기존 계획을 읽으므로 새 자료에 맞춘 재계산을 확인한다.
5. 오류 시 잘못된 자료의 배포를 중지한다. 마지막 검증 자료가 여전히 유효한지 확인하고 더 높은 버전 코드로 수정한다. 내장 자료는 서버에서 즉시 바꿀 수 없다.

## 빌드와 데이터 흐름

- [Gradle](../../android/app/build.gradle.kts)은 com.makchagak.app과 선택적 업로드 키 설정을 사용한다. pubspec은 1.0.0+1이다. SDK 값은 Flutter에서 상속하므로 최종 AAB의 실제 값과 Play 요건을 대조한다.
- [기본 Manifest](../../android/app/src/main/AndroidManifest.xml)는 대략 위치, 알림, 정확한 알람, 재부팅, 진동을 선언한다. 인터넷 권한 유무는 최종 병합 Manifest에서 다시 확인한다. 설치 앱의 SDK와 외부 지도·공유 흐름까지 검토한 뒤 데이터 안전 답안을 확정한다.
- Play 아이콘 512×512 PNG 확인. 기존 CI는 Android APK·AAB를 빌드하지 않는다. 소유자가 보관하는 업로드 키와 Play 앱 서명 키를 구분한다. 키·비밀번호·실사용 위치·Console 계정 정보는 저장소와 테스트 기록에 넣지 않는다.
