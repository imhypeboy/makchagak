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

    // 택시비는 서울 중형택시 실제 요금 체계로 계산한다(기획서 예시값 24,500원 대신).
    test('요금: 막차 1,500원 vs 40% 할증 택시 38,600원, 37,100원 절약', () {
      expect(plan.transitFare, 1500);
      expect(plan.missedTaxiPercent, 40);
      expect(plan.missedTaxiFare, 38600);
      expect(plan.savings, 37100);
      expect(savingsUnitFor(plan.savings).label, '치킨에 맥주까지');
    });

    test('할증 구간: 주간 28,500원, 22~23시 20% 33,600원, 23~02시 40% 38,600원', () {
      expect(plan.dayTaxiFare, 28500);
      expect(plan.taxiFareAt(DateTime(2026, 11, 13, 22, 30)), 33600);
      expect(plan.taxiPercentAt(DateTime(2026, 11, 13, 22, 30)), 20);
      expect(plan.taxiFareAt(DateTime(2026, 11, 14, 1, 59)), 38600);
      expect(plan.taxiFareAt(DateTime(2026, 11, 14, 2, 0)), 33600);
      expect(plan.taxiPercentAt(DateTime(2026, 11, 14, 2, 0)), 20);
      expect(plan.taxiPercentAt(DateTime(2026, 11, 13, 21, 59)), 0);
      expect(plan.taxiFareAt(DateTime(2026, 11, 13, 21, 59)), 28500);
      expect(plan.taxiPercentAt(DateTime(2026, 11, 14, 4, 0)), 0);
    });

    test('서울 밖으로 나가는 구간에는 시계외 할증 20%가 더 붙는다', () {
      // 28.4km → 기본 1.6km를 뺀 26.8km = 131m 단위 205개.
      const units = 205;
      final outsideUnits = (units * plan.taxiOutsideFraction).round();
      final insideUnits = units - outsideUnits;
      expect(plan.taxiOutsideFraction, inInclusiveRange(0.15, 0.9));
      expect(outsideUnits, greaterThan(insideUnits));

      final expected = 6700 + insideUnits * 140 + outsideUnits * 160;
      expect(plan.missedTaxiFare, (expected / 100).round() * 100);
      // 시계외 할증이 없었다면 6,700 + 205 × 140 = 35,400원.
      expect(plan.missedTaxiFare, greaterThan(35400));
    });

    test('00:18의 플랜 B: M5422 막차 2,800원이 먼저, N61 환승은 실제 요금 38,200원', () {
      final alternatives = plan.alternativesAt(DateTime(2026, 11, 14, 0, 18));
      expect(alternatives, hasLength(2));
      expect(alternatives[0].title, '심야 광역버스 M5422번 막차');
      expect(alternatives[0].fare, 2800);
      expect(alternatives[1].title, '심야버스 N61번 → 사당역 환승 후 택시');
      expect(alternatives[1].detail, '강남역 2번 출구 앞 · 6분 뒤 도착');
      expect(alternatives[1].fare, 38200);
      expect(alternatives[1].durationMinutes, 42);
      // 지금 택시(38,600원)와 400원 차이라 절약 배지를 붙이지 않는다.
      expect(alternatives[1].savings, isNull);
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
  });

  group('서울 중형택시 요금 체계', () {
    int fareAt(NightPlan plan, int percent) =>
        plan.taxiBands.firstWhere((b) => b.percent == percent).fare;

    test('서울 안 이동: 기본요금 + 131m당 100·120·140원', () {
      final plan = engine.plan(
        originId: 'jamsil',
        destinationId: 'nowon',
        now: DateTime(2026, 11, 13, 21),
      );
      // 17.7km → 기본 1.6km를 뺀 16.1km = 131m 단위 123개(올림).
      expect(plan.distanceKm, 17.7);
      expect(plan.taxiOutsideFraction, 0);
      expect(plan.dayTaxiFare, 17100); // 4,800 + 123 × 100
      expect(fareAt(plan, 20), 20600); // 5,800 + 123 × 120 = 20,560
      expect(fareAt(plan, 40), 23900); // 6,700 + 123 × 140 = 23,920
    });

    test('기본 거리 근처는 기본요금 수준', () {
      final plan = engine.plan(
        originId: 'gangnam',
        destinationId: 'yangjae',
        now: DateTime(2026, 11, 13, 21),
      );
      // 1.7km → 131m 단위 1개.
      expect(plan.distanceKm, 1.7);
      expect(plan.dayTaxiFare, 4900);
      expect(fareAt(plan, 20), 5900);
      expect(fareAt(plan, 40), 6800);
    });

    test('서울 밖에서 출발하면 시계외 할증을 붙이지 않는다', () {
      final plan = engine.plan(
        originId: 'suwon',
        destinationId: 'gangnam',
        now: DateTime(2026, 11, 13, 21),
      );
      expect(plan.taxiOutsideFraction, 0);
    });

    test('시계외 할증 대상 역은 모두 역 목록에 있다', () {
      final ids = engine.stations.map((s) => s.id).toSet();
      expect(ids.containsAll(engine.outsideSeoulIds), isTrue);
      expect(
        engine.hubs.any((h) => engine.outsideSeoulIds.contains(h.id)),
        isFalse,
      );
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
