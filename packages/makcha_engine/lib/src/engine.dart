import 'dart:math' as math;

import 'models.dart';
import 'seed_data.dart';

/// 계획을 만들 수 없는 입력(없는 역, 출발·도착 동일 등).
class PlanException implements Exception {
  const PlanException(this.message);

  final String message;

  @override
  String toString() => 'PlanException: $message';
}

/// 표본 데이터로 고정해 둔 경로. 값이 있으면 추정식보다 우선한다.
class _CuratedRoute {
  const _CuratedRoute({
    required this.lastTrainMinute,
    required this.distanceKm,
    required this.transitFare,
    required this.alternatives,
  });

  final int lastTrainMinute;
  final double distanceKm;
  final int transitFare;
  final List<NightAlternative> Function(NightPlan plan, DateTime now)
  alternatives;
}

class MakchaEngine {
  const MakchaEngine({
    this.stations = seedStations,
    this.outsideSeoulIds = seedOutsideSeoulIds,
  });

  final List<Station> stations;

  /// 서울 밖(경기·인천)에 있는 역 id. 택시 시계외 할증 판단에 쓴다.
  final Set<String> outsideSeoulIds;

  // ── 서울 중형택시 요금 체계 (2023-02-01 시행, 서울시 공고) ──────────────
  // 기본요금 1.6km: 주간 4,800원 / 22~23시·02~04시 5,800원 / 23~02시 6,700원
  // 거리요금 131m당: 주간 100원 / 20% 구간 120원 / 40% 구간 140원
  // 시계외 할증 20%: 서울 경계를 넘은 구간에 더한다(심야와 합쳐 최대 60%).
  // 정체 시 붙는 시간요금(30초당 100원)은 예측할 수 없어 넣지 않았다.
  static const _taxiBaseKm = 1.6;
  static const _taxiUnitMeters = 131;
  static const _taxiBaseByPercent = {0: 4800, 20: 5800, 40: 6700};
  static const _outsideSurchargePercent = 20;

  // 시계외 구간 비율은 서울을 시청 중심 반경 14km 원으로 보고 추정한다.
  static const _seoulCenterLat = 37.5665;
  static const _seoulCenterLng = 126.9780;
  static const _seoulRadiusKm = 14.0;

  static const _nightBusFare = 2500;
  static const _transitBaseFare = 1550;

  /// 절약액이 이보다 작으면 대안으로서 의미가 없다고 본다.
  static const _minMeaningfulSavings = 1000;

  /// (시작 분, 끝 분, 할증률). 분은 영업일 자정 기준.
  static const _bandDefs = [
    (1320, 1380, 20),
    (1380, 1560, 40),
    (1560, 1680, 20),
  ];

  static final _curated = <String, _CuratedRoute>{
    'gangnam>suwon': _CuratedRoute(
      lastTrainMinute: 23 * 60 + 54,
      distanceKm: 28.4,
      transitFare: 1500,
      alternatives: _gangnamSuwonAlternatives,
    ),
  };

  List<Station> get hubs => [
    for (final s in stations)
      if (s.isHub) s,
  ];

  Station? stationById(String id) {
    for (final s in stations) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// 역 이름이나 호선으로 검색한다. 빈 검색어면 전체를 돌려준다.
  List<Station> search(String query) {
    final q = _normalize(query);
    if (q.isEmpty) return stations;
    return [
      for (final s in stations)
        if (_normalize(s.name).contains(q) ||
            s.lines.any((line) => _normalize(line).contains(q)))
          s,
    ];
  }

  /// 좌표에서 가장 가까운 주요 상권. [maxKm]보다 멀면 null.
  Station? nearestHub(double lat, double lng, {double maxKm = 2.5}) {
    Station? best;
    var bestKm = double.infinity;
    for (final hub in hubs) {
      final km = haversineKm(lat, lng, hub.lat, hub.lng);
      if (km < bestKm) {
        best = hub;
        bestKm = km;
      }
    }
    return bestKm <= maxKm ? best : null;
  }

  /// 새벽 05:00 전은 전날 밤의 연장으로 본다.
  static DateTime serviceDateOf(DateTime now) {
    final shifted = now.subtract(const Duration(hours: 5));
    return DateTime(shifted.year, shifted.month, shifted.day);
  }

  NightPlan plan({
    required String originId,
    required String destinationId,
    required DateTime now,
  }) => planForServiceDate(
    originId: originId,
    destinationId: destinationId,
    serviceDate: serviceDateOf(now),
  );

  NightPlan planForServiceDate({
    required String originId,
    required String destinationId,
    required DateTime serviceDate,
  }) {
    final origin = stationById(originId);
    final destination = stationById(destinationId);
    if (origin == null) throw PlanException('출발역을 찾을 수 없어요: $originId');
    if (destination == null) {
      throw PlanException('도착역을 찾을 수 없어요: $destinationId');
    }
    if (origin.id == destination.id) {
      throw const PlanException('출발역과 도착역이 같아요');
    }

    final day = DateTime(serviceDate.year, serviceDate.month, serviceDate.day);
    final curated = _curated['${origin.id}>${destination.id}'];
    final viaTransfer = !origin.lines.any(destination.lines.contains);
    final distanceKm = curated?.distanceKm ?? _routeKm(origin, destination);
    final lastTrainMinute =
        curated?.lastTrainMinute ??
        _estimateLastTrainMinute(day, distanceKm, viaTransfer);
    // 시계외 할증은 서울에서 출발해 서울 밖으로 나갈 때만 붙는다.
    final outsideFraction =
        !outsideSeoulIds.contains(origin.id) &&
            outsideSeoulIds.contains(destination.id)
        ? _outsideFraction(origin, destination)
        : 0.0;

    return NightPlan(
      origin: origin,
      destination: destination,
      serviceDate: day,
      lastTrainAt: day.add(Duration(minutes: lastTrainMinute)),
      walkMinutes: origin.hub?.walkMinutes ?? 10,
      exitNo: origin.hub?.exitNo,
      viaTransfer: viaTransfer,
      distanceKm: distanceKm,
      transitFare: curated?.transitFare ?? _transitFare(distanceKm),
      dayTaxiFare: _taxiFare(distanceKm, 0, outsideFraction),
      taxiOutsideFraction: outsideFraction,
      taxiBands: [
        for (final (start, end, percent) in _bandDefs)
          TaxiBand(
            startMinute: start,
            endMinute: end,
            percent: percent,
            fare: _taxiFare(distanceKm, percent, outsideFraction),
          ),
      ],
      alternativesBuilder: curated?.alternatives ?? _genericAlternatives,
    );
  }

  // ── 추정식 ────────────────────────────────────────────────────────

  static double _routeKm(Station from, Station to) =>
      _round1(haversineKm(from.lat, from.lng, to.lat, to.lng) * 1.1);

  /// 서울 중형택시 미터 요금(시간요금 제외). [percent]는 심야 할증률(0·20·40),
  /// [outsideFraction]은 전체 거리 중 서울 밖 구간의 비율이다.
  static int _taxiFare(double km, int percent, double outsideFraction) {
    final units = (math.max(0.0, km - _taxiBaseKm) * 1000 / _taxiUnitMeters)
        .ceil();
    final outsideUnits = (units * outsideFraction).round();
    final insideUnits = units - outsideUnits;
    return _round100(
      _taxiBaseByPercent[percent]! +
          insideUnits * (100 + percent) +
          outsideUnits * (100 + percent + _outsideSurchargePercent),
    );
  }

  /// 서울 안 [from]에서 서울 밖 [to]로 가는 직선 경로 중 서울 밖 구간의 비율.
  static double _outsideFraction(Station from, Station to) {
    double centerKm(double t) => haversineKm(
      _seoulCenterLat,
      _seoulCenterLng,
      from.lat + (to.lat - from.lat) * t,
      from.lng + (to.lng - from.lng) * t,
    );
    var fraction = 0.15;
    if (centerKm(0) >= _seoulRadiusKm) {
      fraction = 0.9;
    } else if (centerKm(1) > _seoulRadiusKm) {
      var inside = 0.0;
      var outside = 1.0;
      for (var i = 0; i < 24; i++) {
        final mid = (inside + outside) / 2;
        if (centerKm(mid) < _seoulRadiusKm) {
          inside = mid;
        } else {
          outside = mid;
        }
      }
      fraction = 1 - inside;
    }
    // 경계 근처 역은 원 근사가 어긋날 수 있어 양 끝을 잘라 둔다.
    return fraction.clamp(0.15, 0.9);
  }

  /// 수도권 통합 거리비례 요금(10km 기본, 50km까지 5km마다, 이후 8km마다 100원).
  static int _transitFare(double km) {
    if (km <= 10) return _transitBaseFare;
    if (km <= 50) return _transitBaseFare + ((km - 10) / 5).ceil() * 100;
    return _transitBaseFare + 800 + ((km - 50) / 8).ceil() * 100;
  }

  /// 도착역 운행 종료 시각에서 이동 시간을 거꾸로 빼서 출발역 막차를 추정한다.
  /// 금요일 밤은 평일 시간표, 토·일 밤은 주말 시간표로 본다.
  static int _estimateLastTrainMinute(
    DateTime serviceDate,
    double km,
    bool viaTransfer,
  ) {
    final weekend = serviceDate.weekday >= DateTime.saturday;
    final arrivalCutoff = weekend ? 1440 : 1490;
    final originLast = weekend ? 1425 : 1465;
    final travel = (km * 1.9).round() + 6 + (viaTransfer ? 7 : 0);
    return (arrivalCutoff - travel).clamp(1320, originLast);
  }

  static NightAlternative _firstTrain(NightPlan plan) => NightAlternative(
    title: '첫차까지 기다렸다가 지하철',
    detail: '05:30 전후 첫차 · ${plan.destination.name}까지',
    fare: plan.transitFare,
  );

  static List<NightAlternative> _genericAlternatives(
    NightPlan plan,
    DateTime now,
  ) {
    final taxiNow = plan.taxiFareAt(now);
    final percent = plan.taxiPercentAt(now);
    // 심야버스로 절반쯤 간 뒤 남은 45%를 택시로 간다고 가정한다.
    // 남은 구간은 경로의 뒤쪽이라 서울 밖 비율이 더 높다.
    final relayFare =
        _nightBusFare +
        _taxiFare(
          plan.distanceKm * 0.45,
          percent,
          math.min(1.0, plan.taxiOutsideFraction / 0.45),
        );
    final relaySavings = taxiNow - relayFare;
    return [
      if (relaySavings >= _minMeaningfulSavings)
        NightAlternative(
          title: '심야버스(N버스) → 중간 환승 후 택시',
          detail: '${plan.origin.name} 인근 정류장 · 노선은 지도 앱에서 확인',
          fare: relayFare,
          savings: relaySavings,
          durationMinutes: (plan.distanceKm * 2.2).round() + 15,
        ),
      _firstTrain(plan),
    ];
  }

  static List<NightAlternative> _gangnamSuwonAlternatives(
    NightPlan plan,
    DateTime now,
  ) {
    const n61Anchor = 23 * 60 + 34;
    const n61Headway = 25;
    const n61End = 27 * 60 + 30;
    const m5422Departure = 24 * 60 + 30;
    const m5422Walk = 4;

    final minute = plan.minuteOf(now);
    final taxiNow = plan.taxiFareAt(now);
    final percent = plan.taxiPercentAt(now);
    final alternatives = <NightAlternative>[];

    // 싼 대안을 먼저 보여준다.
    if (minute + m5422Walk <= m5422Departure) {
      alternatives.add(
        const NightAlternative(
          title: '심야 광역버스 M5422번 막차',
          detail: '00:30 출발 · 도보 $m5422Walk분 거리',
          fare: 2800,
        ),
      );
    }
    if (minute <= n61End) {
      final waited = math.max(0, minute - n61Anchor);
      final wait = (n61Headway - waited % n61Headway) % n61Headway;
      // 사당역에서 내려 도착지까지 택시를 타는 구간의 실제 미터 요금.
      final sadang = seedStations.firstWhere((s) => s.id == 'sadang');
      final fare =
          _nightBusFare +
          _taxiFare(
            _routeKm(sadang, plan.destination),
            percent,
            plan.taxiOutsideFraction > 0
                ? _outsideFraction(sadang, plan.destination)
                : 0.0,
          );
      final savings = taxiNow - fare;
      alternatives.add(
        NightAlternative(
          title: '심야버스 N61번 → 사당역 환승 후 택시',
          detail: '${plan.exitLabel} 앞 · ${wait == 0 ? '곧 도착' : '$wait분 뒤 도착'}',
          fare: fare,
          savings: savings >= _minMeaningfulSavings ? savings : null,
          durationMinutes: 42,
        ),
      );
    }
    if (alternatives.isEmpty) return [_firstTrain(plan)];
    return alternatives;
  }
}

/// 절약액을 누구나 바로 체감하는 생활 단위로 바꾼다.
SavingsUnit savingsUnitFor(int savings) {
  if (savings < 6000) return const SavingsUnit('☕', '아메리카노 한 잔');
  if (savings < 12000) return const SavingsUnit('🍜', '국밥 한 그릇');
  if (savings < 20000) return const SavingsUnit('🍻', '생맥주 세 잔');
  if (savings < 30000) return const SavingsUnit('🍗', '치킨 한 마리');
  if (savings < 45000) return const SavingsUnit('🍗', '치킨에 맥주까지');
  return const SavingsUnit('🥩', '삼겹살 2인분');
}

double haversineKm(double lat1, double lng1, double lat2, double lng2) {
  const earthKm = 6371.0;
  double rad(double deg) => deg * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLng = rad(lng2 - lng1);
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(rad(lat1)) *
          math.cos(rad(lat2)) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  return earthKm * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}

String _normalize(String value) {
  final compact = value.replaceAll(RegExp(r'\s+'), '').toLowerCase();
  return compact.endsWith('역') && compact.length > 1
      ? compact.substring(0, compact.length - 1)
      : compact;
}

int _round100(num value) => (value / 100).round() * 100;
double _round1(double value) => (value * 10).round() / 10;
