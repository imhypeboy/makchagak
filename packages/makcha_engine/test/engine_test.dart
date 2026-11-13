import 'package:makcha_engine/makcha_engine.dart';
import 'package:test/test.dart';

void main() {
  const engine = MakchaEngine();

  // 2026-11-13은 금요일.
  NightPlan gangnamSuwon(DateTime now) =>
      engine.plan(originId: 'gangnam', destinationId: 'suwon', now: now);

  group('기획서 예시 경로(강남역 → 수원역)', () {
    final now = DateTime(2026, 11, 13, 23, 28);
    final plan = gangnamSuwon(now);

    test('막차 23:54, 도보 12분, 기상 마지노선 23:42', () {
      expect(plan.lastTrainAt, DateTime(2026, 11, 13, 23, 54));
      expect(plan.walkMinutes, 12);
      expect(plan.wakeDeadlineAt, DateTime(2026, 11, 13, 23, 42));
      expect(plan.vibrateAlertAt, DateTime(2026, 11, 13, 23, 32));
      expect(plan.exitLabel, '강남역 2번 출구');
      expect(plan.viaTransfer, isTrue);
    });

    test('요금: 막차 1,500원 vs 40% 할증 택시 24,500원, 23,000원 절약', () {
      expect(plan.transitFare, 1500);
      expect(plan.missedTaxiPercent, 40);
      expect(plan.missedTaxiFare, 24500);
      expect(plan.savings, 23000);
      expect(savingsUnitFor(plan.savings).label, '치킨 한 마리');
    });

    test('할증 구간: 22~23시 20% 21,200원, 23~02시 40% 24,500원', () {
      expect(plan.taxiFareAt(DateTime(2026, 11, 13, 22, 30)), 21200);
      expect(plan.taxiPercentAt(DateTime(2026, 11, 13, 22, 30)), 20);
      expect(plan.taxiFareAt(DateTime(2026, 11, 14, 1, 59)), 24500);
      expect(plan.taxiPercentAt(DateTime(2026, 11, 14, 2, 0)), 20);
      expect(plan.taxiPercentAt(DateTime(2026, 11, 13, 21, 59)), 0);
      expect(plan.taxiPercentAt(DateTime(2026, 11, 14, 4, 0)), 0);
    });

    test('00:18의 플랜 B: N61 6분 뒤 13,500원(11,000원 절약), M5422 2,800원', () {
      final alternatives = plan.alternativesAt(DateTime(2026, 11, 14, 0, 18));
      expect(alternatives, hasLength(2));
      expect(alternatives[0].title, '심야버스 N61번 → 사당역 환승 후 택시');
      expect(alternatives[0].detail, '강남역 2번 출구 앞 · 6분 뒤 도착');
      expect(alternatives[0].fare, 13500);
      expect(alternatives[0].savings, 11000);
      expect(alternatives[0].durationMinutes, 42);
      expect(alternatives[1].title, '심야 광역버스 M5422번 막차');
      expect(alternatives[1].fare, 2800);
    });

    test('M5422 막차가 떠난 뒤에는 대안에서 빠진다', () {
      final alternatives = plan.alternativesAt(DateTime(2026, 11, 14, 0, 40));
      expect(alternatives.map((a) => a.title), ['심야버스 N61번 → 사당역 환승 후 택시']);
    });
  });

  group('단계 전환', () {
    final plan = gangnamSuwon(DateTime(2026, 11, 13, 20));

    test('마지노선 30분 전까지는 여유', () {
      expect(
        plan.phaseAt(DateTime(2026, 11, 13, 23, 11, 59)),
        PlanPhase.relaxed,
      );
    });
    test('30분 전부터 마지노선까지는 임박', () {
      expect(plan.phaseAt(DateTime(2026, 11, 13, 23, 12)), PlanPhase.imminent);
      expect(
        plan.phaseAt(DateTime(2026, 11, 13, 23, 41, 59)),
        PlanPhase.imminent,
      );
    });
    test('마지노선부터 막차 출발까지는 이동 골든타임', () {
      expect(plan.phaseAt(DateTime(2026, 11, 13, 23, 42)), PlanPhase.golden);
      expect(
        plan.phaseAt(DateTime(2026, 11, 13, 23, 53, 59)),
        PlanPhase.golden,
      );
    });
    test('막차 출발 시각부터는 종료', () {
      expect(plan.phaseAt(DateTime(2026, 11, 13, 23, 54)), PlanPhase.missed);
    });
  });

  group('영업일 경계', () {
    test('새벽 00:18은 전날 밤 계획에 속한다', () {
      final plan = gangnamSuwon(DateTime(2026, 11, 14, 0, 18));
      expect(plan.serviceDate, DateTime(2026, 11, 13));
      expect(plan.phaseAt(DateTime(2026, 11, 14, 0, 18)), PlanPhase.missed);
    });
    test('05:00부터는 새 영업일', () {
      expect(
        MakchaEngine.serviceDateOf(DateTime(2026, 11, 14, 4, 59)),
        DateTime(2026, 11, 13),
      );
      expect(
        MakchaEngine.serviceDateOf(DateTime(2026, 11, 14, 5)),
        DateTime(2026, 11, 14),
      );
    });
  });

  group('추정 경로', () {
    test('먼 곳일수록 막차가 이르고 택시비가 비싸다', () {
      final now = DateTime(2026, 11, 13, 21);
      final near = engine.plan(
        originId: 'gangnam',
        destinationId: 'yangjae',
        now: now,
      );
      final far = engine.plan(
        originId: 'gangnam',
        destinationId: 'uijeongbu',
        now: now,
      );
      expect(far.lastTrainAt.isBefore(near.lastTrainAt), isTrue);
      expect(far.missedTaxiFare, greaterThan(near.missedTaxiFare));
      expect(far.transitFare, greaterThanOrEqualTo(near.transitFare));
    });

    test('토요일 밤은 금요일 밤보다 막차가 이르다', () {
      final friday = engine.planForServiceDate(
        originId: 'hongdae',
        destinationId: 'bupyeong',
        serviceDate: DateTime(2026, 11, 13),
      );
      final saturday = engine.planForServiceDate(
        originId: 'hongdae',
        destinationId: 'bupyeong',
        serviceDate: DateTime(2026, 11, 14),
      );
      expect(
        saturday.minuteOf(saturday.lastTrainAt),
        lessThan(friday.minuteOf(friday.lastTrainAt)),
      );
    });

    test('같은 호선이면 환승 없음, 상권이 아닌 출발역은 출구 번호 없음', () {
      final plan = engine.plan(
        originId: 'sillim',
        destinationId: 'gangbyeon',
        now: DateTime(2026, 11, 13, 21),
      );
      expect(plan.viaTransfer, isFalse);
      expect(plan.exitNo, isNull);
      expect(plan.walkMinutes, 10);
      expect(plan.exitLabel, '신림역 가까운 출구');
    });

    test('40% 구간 요금은 주간 요금의 1.4배를 100원 단위로 맞춘 값', () {
      final plan = engine.plan(
        originId: 'jamsil',
        destinationId: 'nowon',
        now: DateTime(2026, 11, 13, 21),
      );
      final peak = plan.taxiBands.firstWhere((b) => b.percent == 40);
      expect(peak.fare, ((plan.dayTaxiFare * 1.4) / 100).round() * 100);
      expect(peak.fare % 100, 0);
    });
  });

  group('입력 검증', () {
    test('출발역과 도착역이 같으면 거부', () {
      expect(
        () => engine.plan(
          originId: 'gangnam',
          destinationId: 'gangnam',
          now: DateTime(2026, 11, 13, 21),
        ),
        throwsA(isA<PlanException>()),
      );
    });
    test('없는 역이면 거부', () {
      expect(
        () => engine.plan(
          originId: 'gangnam',
          destinationId: 'nowhere',
          now: DateTime(2026, 11, 13, 21),
        ),
        throwsA(isA<PlanException>()),
      );
    });
  });

  group('역 검색과 위치 판별', () {
    test('주요 상권은 8곳이고 그리드 순서를 유지한다', () {
      expect(engine.hubs.map((s) => s.name), [
        '강남역',
        '홍대입구역',
        '성수역',
        '건대입구역',
        '을지로3가역',
        '사당역',
        '종각역',
        '잠실역',
      ]);
    });
    test("'역'을 붙이거나 띄어 써도 찾는다", () {
      expect(engine.search('수원').map((s) => s.id), contains('suwon'));
      expect(engine.search(' 수원역 ').map((s) => s.id), contains('suwon'));
      expect(engine.search('신분당').map((s) => s.id), contains('pangyo'));
      expect(engine.search('없는역이름'), isEmpty);
    });
    test('역 id는 중복되지 않는다', () {
      final ids = engine.stations.map((s) => s.id).toList();
      expect(ids.toSet().length, ids.length);
    });
    test('좌표에서 가까운 상권을 고르고, 멀면 null', () {
      expect(engine.nearestHub(37.4985, 127.0280)?.id, 'gangnam');
      expect(engine.nearestHub(35.1796, 129.0756), isNull);
    });
  });

  test('절약액 생활 단위 경계값', () {
    expect(savingsUnitFor(5999).label, '아메리카노 한 잔');
    expect(savingsUnitFor(6000).label, '국밥 한 그릇');
    expect(savingsUnitFor(19999).label, '생맥주 세 잔');
    expect(savingsUnitFor(23000).label, '치킨 한 마리');
    expect(savingsUnitFor(30000).label, '치킨에 맥주까지');
    expect(savingsUnitFor(45000).label, '삼겹살 2인분');
  });
}
